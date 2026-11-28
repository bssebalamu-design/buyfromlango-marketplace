import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/models/product_model.dart';

void main() {
  test('reads the farmer UUID from farmer_id', () {
    final ProductModel product = ProductModel.fromJson(<String, dynamic>{
      'id': 'listing-1',
      'farmer_id': 'auth-user-1',
      'farmer_phone': '+256771234567',
      'name': 'Maize',
      'price_per_kg': 1200,
      'quantity_kg': 10,
      'status': 'available',
      'created_at': '2026-11-27T00:00:00Z',
    });

    expect(product.farmerId, 'auth-user-1');
  });

  test('reads marketplace ownership from user_id', () {
    final ProductModel product = ProductModel.fromJson(<String, dynamic>{
      'id': 'listing-2',
      'user_id': 'auth-user-2',
      'farmer_phone': '+256771234567',
      'name': 'Beans',
      'price_per_kg': 1800,
      'quantity_kg': 5,
      'status': 'available',
      'created_at': '2026-11-27T00:00:00Z',
    });

    expect(product.userId, 'auth-user-2');
    expect(product.farmerId, 'auth-user-2');
  });

  test('removes repeated location parts', () {
    final ProductModel product = ProductModel.fromJson(<String, dynamic>{
      'id': 'listing-1',
      'farmer_phone': '+256771234567',
      'name': 'Rice',
      'district': 'Otuke',
      'subcounty': 'Barodugu',
      'ward': 'Barodugu',
      'status': 'available',
      'created_at': '2026-11-27T00:00:00Z',
    });

    expect(product.fullLocation, 'Barodugu, Otuke');
    expect(product.displayLocation, 'Barodugu, Otuke');
  });

  test('reads supported price sources and defaults unknown values', () {
    final ProductModel retail = ProductModel.fromJson(<String, dynamic>{
      'id': 'listing-retail',
      'name': 'Maize',
      'price_source': 'Retail',
    });
    final ProductModel fallback = ProductModel.fromJson(<String, dynamic>{
      'id': 'listing-default',
      'name': 'Beans',
      'price_source': 'unrecognized',
    });

    expect(retail.priceSource, 'Retail');
    expect(fallback.priceSource, 'Farmgate');
  });
}
