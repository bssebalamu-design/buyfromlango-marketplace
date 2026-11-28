class ListingComment {
  const ListingComment({
    required this.id,
    required this.productId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.parentCommentId,
  });

  final String id;
  final String productId;
  final String? parentCommentId;
  final String authorName;
  final String body;
  final DateTime createdAt;

  bool get isSellerReply => parentCommentId != null;

  factory ListingComment.fromRow(Map<String, dynamic> row) {
    final DateTime? createdAt = DateTime.tryParse(
      row['created_at']?.toString() ?? '',
    );
    if (createdAt == null) {
      throw const FormatException('A listing comment has an invalid date.');
    }

    return ListingComment(
      id: row['id']?.toString() ?? '',
      productId: row['product_id']?.toString() ?? '',
      parentCommentId: row['parent_comment_id']?.toString(),
      authorName: row['author_name']?.toString() ?? 'Viewer',
      body: row['body']?.toString() ?? '',
      createdAt: createdAt,
    );
  }
}
