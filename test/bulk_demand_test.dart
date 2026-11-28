import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/screens/bulk_demands_screen.dart';

void main() {
  test('reads demand description and buyer contact details', () {
    final BulkDemand demand = BulkDemand.fromRow(<String, dynamic>{
      'id': 'demand-1',
      'product_name': 'Coconut',
      'description': 'Mature coconuts, delivery required',
      'quantity': 1000,
      'unit': 'KG',
      'target_price': 4000,
      'district': 'Lira',
      'buyer_name': 'Amina Okello',
      'buyer_phone': '+256700123456',
      'buyer_address': 'Lira City, Central Division',
      'buyer_user_id': 'buyer-1',
    });

    expect(demand.description, 'Mature coconuts, delivery required');
    expect(demand.buyerName, 'Amina Okello');
    expect(demand.buyerPhone, '+256700123456');
    expect(demand.buyerAddress, 'Lira City, Central Division');
    expect(demand.buyerUserId, 'buyer-1');
  });
}
