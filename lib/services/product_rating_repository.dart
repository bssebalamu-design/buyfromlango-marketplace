import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_rating_summary.dart';

class ProductRatingRepository {
  ProductRatingRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<ProductRatingSummary> loadSummary(String productId) async {
    final dynamic result = await _client.rpc(
      'product_rating_summary',
      params: <String, dynamic>{'p_product_id': productId},
    );
    if (result is! List || result.isEmpty || result.first is! Map) {
      throw StateError('The rating summary response was invalid.');
    }
    return ProductRatingSummary.fromRow(
      Map<String, dynamic>.from(result.first as Map),
    );
  }

  Future<void> submit(String productId, int stars) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError.value(stars, 'stars', 'Rating must be 1-5.');
    }
    await _client.rpc(
      'submit_product_rating',
      params: <String, dynamic>{
        'p_product_id': productId,
        'p_stars': stars,
      },
    );
  }
}
