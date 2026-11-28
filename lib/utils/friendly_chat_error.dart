import 'package:supabase_flutter/supabase_flutter.dart';

String friendlyChatErrorMessage(Object error) {
  if (error is PostgrestException) {
    final String message = error.message.toLowerCase();
    if (message.contains('own listing')) {
      return "You can't start a chat with your own listing.";
    }
    if (message.contains('listing or seller phone number is unavailable')) {
      return 'This seller cannot be contacted right now.';
    }
    if (message.contains('verified phone session is required')) {
      return 'Sign in with your verified phone number to message this seller.';
    }
    return 'Unable to open this chat right now. Please try again.';
  }

  if (error is StateError) return error.message;
  return 'Unable to open this chat right now. Please try again.';
}
