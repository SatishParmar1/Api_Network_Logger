import 'package:api_network_logger/api_network_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Security Redaction Tests', () {
    test('Redactor correctly scrubs default sensitive headers (case-insensitive)', () {
      final headers = {
        'Authorization': 'Bearer my_secret_token_123',
        'cookie': 'session_id=abc; user=satish',
        'X-API-KEY': 'apiKeySecretValue',
        'Content-Type': 'application/json',
      };

      final entry = ApiLogEntry(
        id: 'test-id',
        method: 'POST',
        url: 'https://test.com',
        requestHeaders: headers,
        timestamp: DateTime.now(),
        durationMs: 120,
      );

      const config = ApiLoggerConfig();
      final redacted = Redactor.redact(entry, config);

      expect(redacted.requestHeaders['Authorization'], '[REDACTED]');
      expect(redacted.requestHeaders['cookie'], '[REDACTED]');
      expect(redacted.requestHeaders['X-API-KEY'], '[REDACTED]');
      expect(redacted.requestHeaders['Content-Type'], 'application/json');
    });

    test('Redactor recursively walks and scrubs default sensitive fields from JSON bodies', () {
      const rawJsonBody = '''
      {
        "user": "satish_parmar",
        "password": "super_secret_password_999",
        "token": "bearer_jwt_secret",
        "nested": {
          "client_secret": "client_secret_xyz",
          "cvv": "123",
          "data": "plain_text_ok"
        },
        "array": [
          {
            "card_number": "1111-2222-3333-4444",
            "active": true
          }
        ]
      }
      ''';

      final entry = ApiLogEntry(
        id: 'test-id-2',
        method: 'POST',
        url: 'https://test.com/login',
        requestHeaders: const {},
        requestBody: rawJsonBody,
        timestamp: DateTime.now(),
        durationMs: 15,
      );

      const config = ApiLoggerConfig();
      final redacted = Redactor.redact(entry, config);

      expect(redacted.requestBody, isNotNull);
      expect(redacted.requestBody, isNot(contains('super_secret_password_999')));
      expect(redacted.requestBody, isNot(contains('bearer_jwt_secret')));
      expect(redacted.requestBody, isNot(contains('client_secret_xyz')));
      expect(redacted.requestBody, isNot(contains('1111-2222-3333-4444')));

      // Assert they are replaced with [REDACTED]
      expect(redacted.requestBody, contains('"password":"[REDACTED]"'));
      expect(redacted.requestBody, contains('"token":"[REDACTED]"'));
      expect(redacted.requestBody, contains('"client_secret":"[REDACTED]"'));
      expect(redacted.requestBody, contains('"cvv":"[REDACTED]"'));
      expect(redacted.requestBody, contains('"card_number":"[REDACTED]"'));
      
      // Verify safe data is untouched
      expect(redacted.requestBody, contains('"user":"satish_parmar"'));
      expect(redacted.requestBody, contains('"data":"plain_text_ok"'));
      expect(redacted.requestBody, contains('"active":true'));
    });

    test('Custom redactions can be supplied by the developer via config', () {
      const body = '{"custom_pii": "my_ssn_number_999", "public": "visible_info"}';
      
      final entry = ApiLogEntry(
        id: 'test-id-3',
        method: 'POST',
        url: 'https://test.com',
        requestHeaders: const {'Custom-Auth': 'secret-auth-value'},
        requestBody: body,
        timestamp: DateTime.now(),
        durationMs: 5,
      );

      const config = ApiLoggerConfig(
        redactedHeaders: ['Custom-Auth'],
        redactedFields: ['custom_pii'],
      );

      final redacted = Redactor.redact(entry, config);

      expect(redacted.requestHeaders['Custom-Auth'], '[REDACTED]');
      expect(redacted.requestBody, contains('"custom_pii":"[REDACTED]"'));
      expect(redacted.requestBody, contains('"public":"visible_info"'));
    });
  });
}
