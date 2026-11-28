import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

class UserSession {
  UserSession._();

  static String? getCurrentUserPhone() {
    final String? accessToken =
        Supabase.instance.client.auth.currentSession?.accessToken;
    return phoneFromAccessToken(accessToken);
  }

  static String? phoneFromAccessToken(String? accessToken) {
    if (accessToken == null) return null;
    final List<String> tokenParts = accessToken.split('.');
    if (tokenParts.length != 3) return null;

    try {
      final String payloadString = utf8.decode(
        base64Url.decode(base64Url.normalize(tokenParts[1])),
      );
      final dynamic payload = jsonDecode(payloadString);
      if (payload is Map<String, dynamic>) {
        final dynamic phone = payload['phone'];
        if (phone is String && phone.isNotEmpty) return phone;
      }
    } on FormatException {
      return null;
    }

    return null;
  }
}
