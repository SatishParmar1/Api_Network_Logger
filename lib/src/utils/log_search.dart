import '../models/api_log_entry.dart';

/// Whether the URL, a body or the error of [entry] contains [query], which must be lower case.
bool entryContains(ApiLogEntry entry, String query) {
  return [entry.url, entry.requestBody, entry.responseBody, entry.error]
      .any((text) => text != null && text.toLowerCase().contains(query));
}
