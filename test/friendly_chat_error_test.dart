import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/utils/friendly_chat_error.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('explains that owners cannot chat on their own listings', () {
    final PostgrestException error = PostgrestException(
      message: 'You cannot start a conversation with your own listing',
      code: 'P0001',
    );

    expect(
      friendlyChatErrorMessage(error),
      "You can't start a chat with your own listing.",
    );
  });

  test('hides unexpected database details from the user', () {
    final PostgrestException error = PostgrestException(
      message: 'Internal database error',
      code: 'XX000',
    );

    final String friendlyMessage = friendlyChatErrorMessage(error);
    expect(
      friendlyMessage,
      'Unable to open this chat right now. Please try again.',
    );
    expect(friendlyMessage, isNot(contains('Postgrest')));
    expect(friendlyMessage, isNot(contains('XX000')));
  });
}
