import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/marketplace_request.dart';

class MarketplaceRequestRepository {
  MarketplaceRequestRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> createOffer({
    required String listingId,
    required double amount,
    required String message,
  }) async {
    await _createRequest(
      listingId: listingId,
      requestType: 'offer',
      amount: amount,
      message: message,
    );
  }

  Future<void> createOrder({
    required String listingId,
    required double quantity,
    required String message,
  }) async {
    await _createRequest(
      listingId: listingId,
      requestType: 'order',
      quantity: quantity,
      message: message,
    );
  }

  Future<void> _createRequest({
    required String listingId,
    required String requestType,
    required String message,
    double? amount,
    double? quantity,
  }) async {
    final dynamic result = await _client.rpc(
      'create_marketplace_request',
      params: <String, dynamic>{
        'p_listing_id': listingId,
        'p_request_type': requestType,
        'p_amount': amount,
        'p_quantity': quantity,
        'p_message': message,
      },
    );
    if (result is! String || result.isEmpty) {
      throw StateError('The marketplace request could not be created.');
    }
  }

  Future<List<MarketplaceRequest>> loadMine() async {
    final List<dynamic> rows = await _client
        .from('marketplace_requests')
        .select()
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map(
          (dynamic row) =>
              MarketplaceRequest.fromJson(row as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> updateStatus({
    required String requestId,
    required String status,
  }) async {
    if (!<String>{
      'accepted',
      'declined',
      'cancelled',
      'completed',
    }.contains(status)) {
      throw ArgumentError.value(
        status,
        'status',
        'Unsupported request status.',
      );
    }
    final Map<String, dynamic>? updated = await _client
        .from('marketplace_requests')
        .update(<String, dynamic>{'status': status})
        .eq('id', requestId)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('The request could not be updated.');
    }
  }
}
