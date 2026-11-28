import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/models/product_model.dart';
import 'package:marketplace/widgets/product_image.dart';

void main() {
  const Map<String, String> defaultImages = <String, String>{
    'Gnuts': 'assets/product_defaults/groundnuts.png',
    'Maize': 'assets/product_defaults/maize.png',
    'Beans': 'assets/product_defaults/beans.png',
    'Cassava': 'assets/product_defaults/cassava.png',
  };

  for (final MapEntry<String, String> entry in defaultImages.entries) {
    testWidgets('${entry.key} uses its default listing image', (
      WidgetTester tester,
    ) async {
      final ProductModel product = ProductModel(
        id: 'listing-1',
        farmerPhone: '',
        sellerName: '',
        name: entry.key,
        description: '',
        category: 'Crops',
        pricePerKg: 0,
        quantity: '1',
        unit: 'KG',
        district: '',
        subcounty: '',
        ward: '',
        status: 'available',
        source: '',
        showSellerNumber: false,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 240,
            height: 160,
            child: ProductImage(product: product),
          ),
        ),
      );

      final Image image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, entry.value);
    });
  }
}
