import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/product_model.dart';
import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/product_card.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../market/product_details_screen.dart';

class SavedItemsScreen extends StatelessWidget {
  const SavedItemsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Items'),
        actions: [
          Consumer<MarketProvider>(
            builder: (context, market, _) {
              if (market.savedProducts.isEmpty) return const SizedBox.shrink();
              return TextButton(
                onPressed: () async {
                  final List<String> ids = market.savedIds.toList();
                  for (final String id in ids) {
                    await market.toggleSaved(id);
                  }
                },
                child: const Text('Clear all'),
              );
            },
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: Consumer<MarketProvider>(
          builder: (context, market, _) {
            final List<ProductModel> saved = market.savedProducts;
            if (saved.isEmpty) {
              return ScrollEdgeButtons.builder(
                bottomOffset: 20,
                builder: (ScrollController controller) => ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    GlassContainer(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.bookmark_border,
                            size: 44,
                            color: AppColors.primaryGreen,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No saved items yet',
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap the bookmark on any listing to keep it here for quick comparison and follow-up.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GlassContainer(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Why save listings?',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const _HintRow(
                            icon: Icons.compare_arrows_outlined,
                            text:
                                'Compare prices and quantities before you decide.',
                          ),
                          const SizedBox(height: 8),
                          const _HintRow(
                            icon: Icons.chat_bubble_outline,
                            text:
                                'Return quickly to chat or call when you are ready.',
                          ),
                          const SizedBox(height: 8),
                          const _HintRow(
                            icon: Icons.place_outlined,
                            text:
                                'Keep track of options near your preferred location in Lango.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${saved.length} saved ${saved.length == 1 ? 'item' : 'items'}',
                      style: GoogleFonts.inter(
                        color: AppColors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ScrollEdgeButtons.builder(
                    bottomOffset: 20,
                    builder: (ScrollController controller) => GridView.builder(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.75,
                          ),
                      itemCount: saved.length,
                      itemBuilder: (context, index) {
                        final ProductModel product = saved[index];
                        return ProductCard(
                          product: product,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailsScreen(product: product),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HintRow extends StatelessWidget {
  const _HintRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryGreen),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              color: AppColors.secondaryText,
              fontSize: 13.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
