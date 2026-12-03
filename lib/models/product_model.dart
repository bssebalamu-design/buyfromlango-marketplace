class ProductModel {
  static const List<String> priceSources = <String>[
    'Farmgate',
    'Wholesale',
    'Retail',
  ];

  final String id;
  final String farmerId;
  final String userId;
  final String farmerPhone;
  final String sellerName;
  final String name;
  final String description;
  final String category;
  final double pricePerKg;
  final String priceSource;
  final String quantity;
  final String unit;
  final String district;
  final String subcounty;
  final String ward;
  final String? imageUrl;
  final List<String> imageUrls;
  final String status;
  final String source;
  final bool showSellerNumber;
  final int viewCount;
  final DateTime createdAt;

  ProductModel({
    required this.id,
    this.farmerId = '',
    this.userId = '',
    required this.farmerPhone,
    required this.sellerName,
    required this.name,
    required this.description,
    required this.category,
    required this.pricePerKg,
    this.priceSource = 'Farmgate',
    required this.quantity,
    required this.unit,
    required this.district,
    required this.subcounty,
    required this.ward,
    this.imageUrl,
    this.imageUrls = const <String>[],
    required this.status,
    required this.source,
    required bool showSellerNumber,
    this.viewCount = 0,
    required this.createdAt,
  }) : showSellerNumber =
           showSellerNumber || source.trim().toLowerCase().contains('sms');

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawImageUrls = json['image_urls'];
    final List<String> imageUrls = rawImageUrls is List
        ? rawImageUrls
              .map((dynamic value) => value.toString())
              .where((String value) => value.trim().isNotEmpty)
              .toList()
        : <String>[];
    return ProductModel(
      id: json['id']?.toString() ?? '',
      farmerId: (json['farmer_id'] ?? json['user_id'])?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      farmerPhone: json['farmer_phone']?.toString() ?? '',
      sellerName:
          (json['seller_name'] ??
                  json['farmer_name'] ??
                  json['name_of_seller'] ??
                  '')
              .toString(),
      name: json['name']?.toString() ?? 'Unknown Product',
      description: (json['description'] ?? json['details'] ?? '').toString(),
      category: json['category']?.toString() ?? 'Other',
      pricePerKg: (json['price_per_kg'] ?? 0).toDouble(),
      priceSource: priceSources.contains(json['price_source']?.toString())
          ? json['price_source'].toString()
          : 'Farmgate',
      quantity: json['quantity_kg']?.toString() ?? '1',
      unit: json['unit']?.toString() ?? 'KG',
      district: json['district']?.toString() ?? 'Unknown',
      subcounty: json['subcounty']?.toString() ?? 'Unknown',
      ward: json['ward']?.toString() ?? 'Unknown',
      imageUrl:
          json['image_url']?.toString() ??
          (imageUrls.isEmpty ? null : imageUrls.first),
      imageUrls: imageUrls,
      status: json['status']?.toString() ?? 'available',
      source: json['source']?.toString() ?? 'sms',
      showSellerNumber:
          json['show_seller_number'] == true ||
          json['show_seller_number']?.toString().toLowerCase() == 'true',
      viewCount: int.tryParse(json['view_count']?.toString() ?? '') ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  String get displayLocation => fullLocation;

  bool get isSmsListing => source.trim().toLowerCase().contains('sms');

  List<String> get galleryImageUrls {
    final List<String> urls = imageUrls.isNotEmpty
        ? imageUrls
        : <String>[if (imageUrl?.trim().isNotEmpty == true) imageUrl!.trim()];
    if (urls.isNotEmpty && imageUrl?.trim().isNotEmpty == true) {
      return <String>{imageUrl!.trim(), ...urls}.toList();
    }
    return urls;
  }

  String get fullLocation {
    final List<String> parts = _uniqueLocationParts(<String>[
      ward,
      subcounty,
      district,
    ]);
    if (parts.isEmpty) return 'Lango';
    return parts.join(', ');
  }

  String get mapSearchAddress {
    final List<String> parts = _uniqueLocationParts(<String>[
      ward,
      subcounty,
      district,
      'Uganda',
    ]);
    if (parts.length == 1) return 'Lango, Uganda';
    return parts.join(', ');
  }

  static List<String> _uniqueLocationParts(List<String> values) {
    final List<String> parts = <String>[];
    final Set<String> seen = <String>{};
    for (final String value in values) {
      final String trimmed = value.trim();
      final String normalized = trimmed.toLowerCase();
      if (trimmed.isEmpty ||
          normalized == 'unknown' ||
          seen.contains(normalized)) {
        continue;
      }
      seen.add(normalized);
      parts.add(trimmed);
    }
    return parts;
  }
}
