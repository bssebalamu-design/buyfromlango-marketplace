class MarketplaceRequest {
  const MarketplaceRequest({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.listingCategory,
    required this.requestType,
    required this.buyerId,
    required this.sellerId,
    required this.unitPrice,
    required this.quantity,
    required this.unit,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String listingId;
  final String listingTitle;
  final String listingCategory;
  final String requestType;
  final String buyerId;
  final String sellerId;
  final double unitPrice;
  final double? quantity;
  final String unit;
  final String message;
  final String status;
  final DateTime createdAt;

  bool get isOffer => requestType == 'offer';
  bool get isOrder => requestType == 'order';

  factory MarketplaceRequest.fromJson(Map<String, dynamic> json) {
    final dynamic rawQuantity = json['quantity'];
    return MarketplaceRequest(
      id: json['id']?.toString() ?? '',
      listingId: json['listing_id']?.toString() ?? '',
      listingTitle: json['listing_title']?.toString() ?? 'Marketplace listing',
      listingCategory: json['listing_category']?.toString() ?? 'Other',
      requestType: json['request_type']?.toString() ?? 'order',
      buyerId: json['buyer_id']?.toString() ?? '',
      sellerId: json['seller_id']?.toString() ?? '',
      unitPrice: double.tryParse(json['unit_price']?.toString() ?? '') ?? 0,
      quantity: rawQuantity == null
          ? null
          : double.tryParse(rawQuantity.toString()),
      unit: json['unit']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
