import 'package:supabase_flutter/supabase_flutter.dart';

String friendlyErrorMessage(
  Object? error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error is AuthException) {
    final String message = error.message.toLowerCase();
    if (message.contains('invalid') || message.contains('credential')) {
      return 'The phone number or PIN is incorrect.';
    }
    if (message.contains('expired') || message.contains('session')) {
      return 'Your sign-in has expired. Please sign in again.';
    }
    if (message.contains('network')) {
      return 'Check your internet connection and try again.';
    }
  }

  if (error is PostgrestException) {
    final String message = error.message.toLowerCase();
    if (message.contains('duplicate') ||
        message.contains('unique') ||
        error.code == '23505') {
      return 'This information is already registered. Please use a different value.';
    }
    if (message.contains('permission') ||
        message.contains('policy') ||
        message.contains('unauthorized') ||
        error.code == '42501') {
      return 'You do not have permission to perform this action.';
    }
    if (message.contains('network') || message.contains('fetch')) {
      return 'Check your internet connection and try again.';
    }
    if (message.contains('phone') && message.contains('already')) {
      return 'This phone number is already registered. Please sign in instead.';
    }
  }

  if (error is FunctionException) {
    if (error.status == 429) {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    if (error.status == 401) {
      return 'Please sign in again and try once more.';
    }
    if (error.status == 404) {
      return 'This account or listing could not be found.';
    }
    if (error.status == 409) {
      return 'This phone number is already registered. Please sign in instead.';
    }
  }

  if (error is FormatException) {
    return 'Please check the information you entered and try again.';
  }

  if (error is StateError) {
    final String message = error.message.toString().toLowerCase();
    if (message.contains('internet') || message.contains('network')) {
      return 'Check your internet connection and try again.';
    }
  }

  final String raw = error?.toString().toLowerCase() ?? '';
  if (raw.contains('socketexception') ||
      raw.contains('timed out') ||
      raw.contains('network is unreachable') ||
      raw.contains('failed host lookup')) {
    return 'Check your internet connection and try again.';
  }
  if (raw.contains('permission') || raw.contains('denied')) {
    return 'You do not have permission to perform this action.';
  }
  return fallback;
}
