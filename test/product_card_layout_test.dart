import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/models/product_model.dart';
import 'package:marketplace/providers/market_provider.dart';
import 'package:marketplace/widgets/product_card.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('product card fits a compact mobile card without overflow', (
    WidgetTester tester,
  ) async {
    final _StubMarketProvider market = _StubMarketProvider();
    addTearDown(market.dispose);

    final ProductModel product = ProductModel(
      id: 'compact-listing',
      farmerPhone: '',
      sellerName: '',
      name: 'A very long product name that needs truncating',
      description: '',
      category: 'Crops',
      pricePerKg: 123456789,
      quantity: '1',
      unit: 'KG',
      district: 'A long district name',
      subcounty: 'A long subcounty name',
      ward: 'A long ward name',
      status: 'available',
      source: 'app',
      showSellerNumber: false,
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<MarketProvider>.value(
        value: market,
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 170,
                height: 180,
                child: ProductCard(product: product, onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}

class _StubMarketProvider extends ChangeNotifier implements MarketProvider {
  @override
  bool isSaved(String productId) => false;

  @override
  bool isNewToday(ProductModel product) => false;

  @override
  bool isBudgetDeal(ProductModel product) => false;

  @override
  Future<void> toggleSaved(String productId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
