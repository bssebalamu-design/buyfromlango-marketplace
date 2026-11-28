import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/listing_comment_model.dart';

class ListingCommentRepository {
  ListingCommentRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<ListingComment>> loadForProduct(String productId) async {
    final List<dynamic> rows = await _client
        .from('product_comments')
        .select(
          'id, product_id, parent_comment_id, author_name, body, created_at',
        )
        .eq('product_id', productId)
        .order('created_at', ascending: false);
    return rows
        .map(
          (dynamic row) => ListingComment.fromRow(row as Map<String, dynamic>),
        )
        .toList();
  }

  Future<Map<String, int>> loadTopLevelCounts(
    Iterable<String> productIds,
  ) async {
    final List<String> ids = productIds.toSet().toList();
    if (ids.isEmpty) return <String, int>{};

    final List<dynamic> rows = await _client
        .from('product_comments')
        .select('product_id')
        .inFilter('product_id', ids)
        .isFilter('parent_comment_id', null);
    final Map<String, int> counts = <String, int>{};
    for (final dynamic row in rows) {
      final String productId =
          (row as Map<String, dynamic>)['product_id']?.toString() ?? '';
      if (productId.isNotEmpty) {
        counts.update(productId, (int count) => count + 1, ifAbsent: () => 1);
      }
    }
    return counts;
  }

  Future<void> post({
    required String productId,
    required String authorName,
    required String body,
    String? parentCommentId,
  }) async {
    final String text = body.trim();
    final String name = authorName.trim();
    if (text.isEmpty || text.length > 1000) {
      throw ArgumentError.value(body, 'body', 'Comment must be 1-1000 chars.');
    }
    if (name.isEmpty || name.length > 80) {
      throw ArgumentError.value(
        authorName,
        'authorName',
        'A display name is required.',
      );
    }
    await _client.rpc(
      'post_listing_comment',
      params: <String, dynamic>{
        'p_product_id': productId,
        'p_parent_comment_id': parentCommentId,
        'p_author_name': name,
        'p_body': text,
      },
    );
  }

  RealtimeChannel watchProduct(String productId, void Function() onChanged) {
    final RealtimeChannel channel = _client
        .channel('product-comments-${Uri.encodeComponent(productId)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'product_comments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'product_id',
            value: productId,
          ),
          callback: (_) => onChanged(),
        );
    return channel.subscribe();
  }

  Future<void> removeChannel(RealtimeChannel channel) =>
      _client.removeChannel(channel);
}
