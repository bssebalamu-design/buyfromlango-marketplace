import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/models/marketplace_request.dart';
import 'package:marketplace/utils/listing_options.dart';

void main() {
  test('supports Services, Supplies, and Jobs listing categories', () {
    expect(
      ListingOptions.categories,
      containsAll(<String>['Services', 'Supplies', 'Jobs']),
    );
  });

  test('parses offer requests without an order quantity', () {
    final MarketplaceRequest request =
        MarketplaceRequest.fromJson(<String, dynamic>{
          'id': 'request-1',
          'listing_id': 'listing-1',
          'listing_title': 'Maize',
          'listing_category': 'Crops',
          'request_type': 'offer',
          'buyer_id': 'buyer-1',
          'seller_id': 'seller-1',
          'unit_price': '1200',
          'quantity': null,
          'unit': 'KG',
          'status': 'pending',
          'created_at': '2026-12-14T00:00:00Z',
        });

    expect(request.isOffer, isTrue);
    expect(request.quantity, isNull);
    expect(request.unitPrice, 1200);
    expect(request.status, 'pending');
  });

  test('parses a job application as an order request', () {
    final MarketplaceRequest request =
        MarketplaceRequest.fromJson(<String, dynamic>{
          'id': 'request-2',
          'listing_id': 'listing-2',
          'listing_title': 'Farm worker',
          'listing_category': 'Jobs',
          'request_type': 'order',
          'buyer_id': 'applicant-1',
          'seller_id': 'poster-1',
          'unit_price': '50000',
          'quantity': '1',
          'unit': 'Day',
          'status': 'accepted',
          'created_at': '2026-12-14T00:00:00Z',
        });

    expect(request.isOrder, isTrue);
    expect(request.listingCategory, 'Jobs');
    expect(request.quantity, 1);
  });
}
