import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/product_model.dart';
import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import 'product_details_screen.dart';

class MarketInsightsScreen extends StatelessWidget {
  const MarketInsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final MarketProvider provider = context.watch<MarketProvider>();
    final products = provider.mostViewedProducts;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Market insights & prices',
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                GlassContainer(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Price levels',
                        style: GoogleFonts.poppins(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (
                            int index = 0;
                            index < ProductModel.priceSources.length;
                            index++
                          ) ...[
                            if (index > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _PriceLevel(
                                name: ProductModel.priceSources[index],
                                products: provider.allProducts
                                    .where(
                                      (product) =>
                                          product.priceSource ==
                                          ProductModel.priceSources[index],
                                    )
                                    .toList(),
                                histories: provider.priceHistory.values
                                    .map(
                                      (bySource) =>
                                          bySource[ProductModel
                                              .priceSources[index]] ??
                                          const <double>[],
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Averages use current listings; trends use recorded price history.',
                        style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Listing price analysis',
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: products.isEmpty
                      ? Center(
                          child: Text(
                            'Market insights will appear when listings are available.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: products.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            final product = products[index];
                            final List<double> history =
                                provider.priceHistory[product.name
                                    .trim()
                                    .toLowerCase()]?[product.priceSource] ??
                                const <double>[];
                            return GlassContainer(
                              borderRadius: 18,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ProductDetailsScreen(product: product),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  product.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${product.displayLocation}\n'
                                      'Current ${product.priceSource} price: '
                                      '${product.pricePerKg.toStringAsFixed(0)} UGX',
                                      style: GoogleFonts.inter(
                                        color: AppColors.textSecondary,
                                        height: 1.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _PriceTrend(history: history),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.visibility_outlined,
                                      color: AppColors.primaryGreen,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      product.viewCount.toString(),
                                      style: GoogleFonts.inter(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceTrend extends StatelessWidget {
  const _PriceTrend({required this.history});

  final List<double> history;

  @override
  Widget build(BuildContext context) {
    if (history.length < 2) {
      return const _TrendLabel(
        label: 'Trend data pending',
        icon: Icons.trending_flat,
        color: AppColors.secondaryText,
      );
    }

    final double firstPrice = history.first;
    final double latestPrice = history.last;
    final double difference = latestPrice - firstPrice;
    if (difference == 0) {
      return const _TrendLabel(
        label: 'Stable',
        icon: Icons.trending_flat,
        color: AppColors.primaryGreen,
      );
    }

    final bool rising = difference > 0;
    final double percentChange = difference.abs() / firstPrice * 100;
    return _TrendLabel(
      label:
          '${rising ? 'Rising' : 'Falling'} ${percentChange.toStringAsFixed(1)}%',
      icon: rising ? Icons.trending_up : Icons.trending_down,
      color: rising ? AppColors.primaryGreen : AppColors.errorRed,
    );
  }
}

class _PriceLevel extends StatelessWidget {
  const _PriceLevel({
    required this.name,
    required this.products,
    required this.histories,
  });

  final String name;
  final List<ProductModel> products;
  final List<List<double>> histories;

  String get _trend {
    final List<double> changes = histories
        .where((history) => history.length > 1 && history.first > 0)
        .map(
          (history) => ((history.last - history.first) / history.first) * 100,
        )
        .toList();
    if (changes.isEmpty) return 'Trend pending';
    final double averageChange =
        changes.reduce((double first, double second) => first + second) /
        changes.length;
    if (averageChange.abs() < 1) return 'Stable';
    return averageChange > 0 ? 'Rising' : 'Falling';
  }

  double get _averagePrice {
    if (products.isEmpty) return 0;
    return products
            .map((product) => product.pricePerKg)
            .reduce((double first, double second) => first + second) /
        products.length;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          products.isEmpty
              ? 'No listings'
              : '${_averagePrice.toStringAsFixed(0)} UGX avg',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _trend,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: _trend == 'Rising'
                ? AppColors.primaryGreen
                : _trend == 'Falling'
                ? AppColors.errorRed
                : AppColors.secondaryText,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _TrendLabel extends StatelessWidget {
  const _TrendLabel({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
