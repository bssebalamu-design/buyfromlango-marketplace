class ProductRatingSummary {
  const ProductRatingSummary({
    required this.average,
    required this.count,
    this.myRating,
  });

  static const ProductRatingSummary empty = ProductRatingSummary(
    average: 0,
    count: 0,
  );

  final double average;
  final int count;
  final int? myRating;

  factory ProductRatingSummary.fromRow(Map<String, dynamic> row) {
    final dynamic averageValue = row['average_rating'];
    final dynamic countValue = row['rating_count'];
    final dynamic ratingValue = row['my_rating'];
    return ProductRatingSummary(
      average: averageValue is num
          ? averageValue.toDouble()
          : double.tryParse(averageValue?.toString() ?? '') ?? 0,
      count: countValue is num
          ? countValue.toInt()
          : int.tryParse(countValue?.toString() ?? '') ?? 0,
      myRating: ratingValue == null
          ? null
          : ratingValue is num
          ? ratingValue.toInt()
          : int.tryParse(ratingValue.toString()),
    );
  }
}
