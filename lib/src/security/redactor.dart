import 'dart:convert';
import '../config/api_logger_config.dart';
import '../models/api_log_entry.dart';
import '../utils/json_safe.dart';

/// Security engine that strips PII, authorization details, passwords,
/// and credentials from everything the logger writes to local storage.
///
/// Names are matched ignoring case, `_` and `-`, so `access_token` also covers
/// `accessToken` and `Access-Token`.
class Redactor {
  static const String _mask = '[REDACTED]';

  /// Marker that [ApiLogEntry.create] adds to the end of a shortened body.
  static final RegExp _truncationMarker = RegExp(r'\n\n\[truncated: \d+ bytes omitted\]$');

  /// `user:password@` in front of a host name.
  static final RegExp _userInfoPattern = RegExp(r'([a-zA-Z][a-zA-Z0-9+.\-]*://)([^/?#@\s]+)@');

  /// A whole `a=1&b=2` form body. Encoded forms never hold raw spaces.
  static final RegExp _formBody = RegExp(r'^[A-Za-z0-9_\-.%\[\]+]+=\S*$');

  /// Redacts sensitive information from an [ApiLogEntry] according to the [ApiLoggerConfig].
  /// This executes on-device and pre-storage so that plaintext secrets never touch disk.
  static ApiLogEntry redact(ApiLogEntry entry, ApiLoggerConfig config) {
    final fields = _normalizeAll(config.redactedFields);
    final headers = _normalizeAll(config.redactedHeaders);
    final all = fields.union(headers);

    return ApiLogEntry(
      id: entry.id,
      method: entry.method,
      url: _redactUrl(entry.url, all),
      requestHeaders: _redactHeaders(entry.requestHeaders, headers, all),
      requestBody: _redactBody(entry.requestBody, fields, all),
      statusCode: entry.statusCode,
      responseHeaders:
          entry.responseHeaders != null ? _redactHeaders(entry.responseHeaders!, headers, all) : null,
      responseBody: _redactBody(entry.responseBody, fields, all),
      durationMs: entry.durationMs,
      error: entry.error != null ? _scrubText(entry.error!, all) : null,
      timestamp: entry.timestamp,
      isOffline: entry.isOffline,
      isCompressed: entry.isCompressed,
      deviceContext: entry.deviceContext != null ? redactMap(entry.deviceContext!, config) : null,
    );
  }

  /// Redacts sensitive query parameters, fragments and `user:password@` parts of [url].
  static String redactUrl(String url, ApiLoggerConfig config) {
    return _redactUrl(url, _allNames(config));
  }

  /// Redacts free-form [data] such as route arguments or a system trace payload.
  ///
  /// Values that JSON cannot hold are converted to text first, so the result can
  /// always be stored.
  static Map<String, dynamic> redactMap(Map<dynamic, dynamic> data, ApiLoggerConfig config) {
    final names = _allNames(config);
    return _redactValue(toJsonSafeMap(data), names, (text) => _scrubText(text, names)) as Map<String, dynamic>;
  }

  /// Whether values stored under [name] have to be redacted.
  static bool isSensitiveName(String name, ApiLoggerConfig config) => _isSensitive(name, _allNames(config));

  static Set<String> _allNames(ApiLoggerConfig config) {
    return _normalizeAll(config.redactedFields).union(_normalizeAll(config.redactedHeaders));
  }

  static Set<String> _normalizeAll(List<String> names) => names.map(_normalize).toSet();

  static final RegExp _separators = RegExp(r'[_\-\s]');

  static String _normalize(String name) => name.toLowerCase().replaceAll(_separators, '');

  /// Also looks inside grouped names such as `user[password]` or `user.password`.
  static bool _isSensitive(String name, Set<String> names) {
    if (names.contains(_normalize(name))) return true;
    if (!name.contains('[') && !name.contains('.')) return false;
    return name.split(RegExp(r'[\[\].]+')).any((part) => part.isNotEmpty && names.contains(_normalize(part)));
  }

  static bool _isSensitiveEncoded(String name, Set<String> names) {
    String decoded = name;
    try {
      decoded = Uri.decodeQueryComponent(name);
    } catch (_) {
      // Not valid percent-encoding, compare the raw name.
    }
    return _isSensitive(decoded, names);
  }

  static Map<String, String> _redactHeaders(
    Map<String, String> headers,
    Set<String> redactedHeaders,
    Set<String> allNames,
  ) {
    return headers.map((key, value) {
      if (redactedHeaders.contains(_normalize(key))) return MapEntry(key, _mask);
      // Headers such as Location and Referer carry full URLs.
      return MapEntry(key, value.contains('=') ? _redactUrl(value, allNames) : value);
    });
  }

  static String _redactUrl(String url, Set<String> names) => _scrubPairs(url, names);

  static String? _redactBody(String? body, Set<String> fields, Set<String> allNames) {
    if (body == null || body.isEmpty) return body;
    if (body.startsWith('[Binary Content:')) return body; // Summary only, holds no payload

    final marker = _truncationMarker.firstMatch(body);
    if (marker == null) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map || decoded is List) {
          return jsonEncode(_redactValue(decoded, fields, (text) => _scrubPairs(_scrubJson(text, fields), allNames)));
        }
      } catch (_) {
        // Not valid JSON, handled as text below.
      }
      return _scrubText(body, allNames);
    }

    // A shortened body is no longer valid JSON, so it has to be scrubbed as text.
    return _scrubText(body.substring(0, marker.start), allNames) + marker.group(0)!;
  }

  /// Recursively walks decoded JSON to mask matching keys. Remaining strings go through [scrub].
  static dynamic _redactValue(dynamic value, Set<String> names, String Function(String) scrub) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString():
              _isSensitive(entry.key.toString(), names) ? _mask : _redactValue(entry.value, names, scrub),
      };
    }
    if (value is List) {
      return value.map((item) => _redactValue(item, names, scrub)).toList();
    }
    if (value is String) return scrub(value);
    return value;
  }

  /// Masks secrets in text of any kind: broken JSON, form bodies, URLs and printed objects.
  static String _scrubText(String text, Set<String> names) {
    if (_formBody.hasMatch(text)) {
      return text.split('&').map((pair) {
        final split = pair.indexOf('=');
        if (split <= 0 || !_isSensitiveEncoded(pair.substring(0, split), names)) return _scrubPairs(pair, names);
        return '${pair.substring(0, split)}=$_mask';
      }).join('&');
    }

    final scrubbed = _scrubPairs(_scrubJson(text, names), names);
    return _maskLabels(scrubbed, names);
  }

  static String _scrubPairs(String text, Set<String> names) {
    final result = text.contains('@') ? text.replaceAllMapped(_userInfoPattern, (m) => '${m[1]}REDACTED@') : text;
    return _maskPairs(result, names);
  }

  /// Masks `name=value` pairs from a URL, a form body or free text.
  static String _maskPairs(String text, Set<String> names) {
    return _maskValues(
      text,
      separator: '=',
      names: names,
      isNameChar: (char) => _isWordChar(char) || char == 0x2E || char == 0x25 || char == _openBracket || char == _closeBracket, // . %
      canPrecedeName: (_) => true,
      endsValue: (char) => char <= 0x20 || const {0x26, 0x23, 0x3B, _quote, 0x27, 0x3C, 0x3E}.contains(char), // & # ; " ' < >
    );
  }

  /// Masks `name: value` pairs, as printed by Dart objects and exceptions.
  static String _maskLabels(String text, Set<String> names) {
    return _maskValues(
      text,
      separator: ':',
      names: names,
      isNameChar: _isWordChar,
      canPrecedeName: (char) => char <= 0x20 || const {_openBrace, 0x28, _openBracket, _comma}.contains(char), // {([,
      endsValue: (char) => const {_comma, 0x29, _closeBrace, _closeBracket, _lineFeed, _carriageReturn}.contains(char), // ,)}]
    );
  }

  /// Looks at the name in front of each [separator], and masks the value behind it if the name is sensitive.
  static String _maskValues(
    String text, {
    required String separator,
    required Set<String> names,
    required bool Function(int) isNameChar,
    required bool Function(int) canPrecedeName,
    required bool Function(int) endsValue,
  }) {
    final out = StringBuffer();
    var copied = 0;

    for (var at = text.indexOf(separator); at != -1; at = text.indexOf(separator, at + 1)) {
      if (at < copied) continue;

      var nameStart = at;
      while (nameStart > copied && isNameChar(text.codeUnitAt(nameStart - 1))) {
        nameStart--;
      }
      if (nameStart == at) continue;
      if (nameStart > 0 && !canPrecedeName(text.codeUnitAt(nameStart - 1))) continue;
      if (!_isSensitiveEncoded(text.substring(nameStart, at), names)) continue;

      var valueStart = at + 1;
      while (valueStart < text.length && (text[valueStart] == ' ' || text[valueStart] == '\t')) {
        valueStart++;
      }
      // `name= next` is an empty value, while `name: value` has a space in between
      if (valueStart > at + 1 && endsValue(0x20)) continue;
      if (text.startsWith(_mask, valueStart)) continue;

      var valueEnd = valueStart;
      while (valueEnd < text.length && !endsValue(text.codeUnitAt(valueEnd))) {
        valueEnd++;
      }
      if (valueEnd == valueStart) continue;

      out.write(text.substring(copied, valueStart));
      out.write(_mask);
      copied = valueEnd;
    }

    if (copied == 0) return text;
    out.write(text.substring(copied));
    return out.toString();
  }

  /// Letters, digits, `_` and `-`.
  static bool _isWordChar(int char) {
    return (char >= 0x61 && char <= 0x7A) ||
        (char >= 0x41 && char <= 0x5A) ||
        (char >= 0x30 && char <= 0x39) ||
        char == 0x5F ||
        char == 0x2D;
  }

  /// Masks values in JSON text without decoding it, so it also works when the end is cut off.
  static String _scrubJson(String text, Set<String> names) {
    if (!text.contains('"')) return text;

    final out = StringBuffer();
    var copied = 0; // Everything before this index is already in [out]
    var i = 0;

    while (i < text.length) {
      i = text.indexOf('"', i);
      if (i == -1) break;

      final end = _endOfString(text, i);
      final colon = _skipSpaces(text, end);
      final isKey = colon < text.length && text.codeUnitAt(colon) == _colon;

      if (isKey && _isSensitive(text.substring(i + 1, end - 1), names)) {
        final valueStart = _skipSpaces(text, colon + 1);
        final valueEnd = _endOfValue(text, valueStart);
        if (valueEnd > valueStart) {
          out.write(text.substring(copied, valueStart));
          out.write('"$_mask"');
          copied = valueEnd;
        }
        i = valueEnd;
        continue;
      }

      if (!isKey) {
        final token = text.substring(i, end);
        final replacement = _scrubEmbeddedJson(token, names);
        if (replacement != null) {
          out.write(text.substring(copied, i));
          out.write(replacement);
          copied = end;
        }
      }
      i = isKey ? colon + 1 : end;
    }

    if (copied == 0) return text;
    out.write(text.substring(copied));
    return out.toString();
  }

  /// Handles JSON that is itself stored inside a JSON string. Returns null when nothing changed.
  static String? _scrubEmbeddedJson(String token, Set<String> names) {
    if (!token.contains(r'\"')) return null;

    final inner = _decodeString(token);
    if (inner == null) return null;

    final scrubbed = _scrubJson(inner, names);
    return scrubbed == inner ? null : jsonEncode(scrubbed);
  }

  /// Decodes a JSON string that may be cut off, even in the middle of an escape such as `\u00e9`.
  static String? _decodeString(String token) {
    const longestEscape = 6;
    final candidates = [
      token,
      for (var cut = 0; cut <= longestEscape && cut < token.length; cut++)
        '${token.substring(0, token.length - cut)}"',
    ];
    for (final candidate in candidates) {
      try {
        return jsonDecode(candidate) as String;
      } catch (_) {
        // Try with one character less
      }
    }
    return null;
  }

  static const int _quote = 0x22; // "
  static const int _comma = 0x2C;
  static const int _colon = 0x3A;
  static const int _openBracket = 0x5B;
  static const int _backslash = 0x5C;
  static const int _closeBracket = 0x5D;
  static const int _openBrace = 0x7B;
  static const int _closeBrace = 0x7D;
  static const int _lineFeed = 0x0A;
  static const int _carriageReturn = 0x0D;

  /// Index just after the string that opens at [start], or the end of [text] if it never closes.
  static int _endOfString(String text, int start) {
    for (var i = start + 1; i < text.length; i++) {
      final char = text.codeUnitAt(i);
      if (char == _backslash) {
        i++;
      } else if (char == _quote) {
        return i + 1;
      }
    }
    return text.length;
  }

  static int _endOfValue(String text, int start) {
    if (start >= text.length) return text.length;

    final first = text.codeUnitAt(start);
    if (first == _quote) return _endOfString(text, start);

    final isNested = first == _openBrace || first == _openBracket;
    var depth = 0;
    var i = start;
    while (i < text.length) {
      final char = text.codeUnitAt(i);
      if (isNested) {
        if (char == _quote) {
          i = _endOfString(text, i);
          continue;
        }
        if (char == _openBrace || char == _openBracket) depth++;
        if (char == _closeBrace || char == _closeBracket) {
          depth--;
          if (depth == 0) return i + 1;
        }
      } else if (char == _comma ||
          char == _closeBrace ||
          char == _closeBracket ||
          char == _lineFeed ||
          char == _carriageReturn) {
        return i;
      }
      i++;
    }
    return text.length;
  }

  static int _skipSpaces(String text, int start) {
    var i = start;
    while (i < text.length && text.codeUnitAt(i) <= 0x20) {
      i++;
    }
    return i;
  }
}
