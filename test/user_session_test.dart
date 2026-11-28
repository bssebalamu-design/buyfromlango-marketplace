import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/utils/user_session.dart';

String _makeJwt(Map<String, Object> payload) {
  final String encodedPayload = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encodedPayload.signature';
}

void main() {
  group('UserSession.phoneFromAccessToken', () {
    test('reads the custom phone claim', () {
      final String jwt = _makeJwt(<String, Object>{
        'phone': '+256771234567',
      });

      expect(UserSession.phoneFromAccessToken(jwt), '+256771234567');
    });

    test('returns null for malformed tokens or missing phone claims', () {
      expect(UserSession.phoneFromAccessToken(null), isNull);
      expect(UserSession.phoneFromAccessToken('not-a-jwt'), isNull);
      expect(UserSession.phoneFromAccessToken('header.e30.signature'), isNull);
    });
  });
}
