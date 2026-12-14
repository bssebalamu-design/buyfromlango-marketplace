import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/product_model.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/product_card.dart';
import '../../widgets/scroll_edge_buttons.dart';
import 'product_details_screen.dart';

class SellerCatalogScreen extends StatefulWidget {
  const SellerCatalogScreen({
    super.key,
    required this.sellerName,
    required this.userId,
    required this.farmerId,
    required this.phone,
  });

  final String sellerName;
  final String userId;
  final String farmerId;
  final String phone;

  @override
  State<SellerCatalogScreen> createState() => _SellerCatalogScreenState();
}

class _SellerCatalogScreenState extends State<SellerCatalogScreen> {
  static const int _pageSize = 30;

  final ScrollController _scrollController = ScrollController();
  List<ProductModel> _products = <ProductModel>[];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<List<dynamic>> _fetchPage(int offset) {
    final SupabaseClient client = Supabase.instance.client;
    final String userId = widget.userId.trim();
    final String farmerId = widget.farmerId.trim();
    final String phone = widget.phone.trim();
    if (farmerId.isNotEmpty) {
      return client
          .from('products')
          .select()
          .eq('farmer_id', farmerId)
          .eq('status', 'available')
          .order('created_at', ascending: false)
          .range(offset, offset + _pageSize - 1);
    }
    if (userId.isNotEmpty) {
      return client
          .from('products')
          .select()
          .eq('farmer_id', userId)
          .eq('status', 'available')
          .order('created_at', ascending: false)
          .range(offset, offset + _pageSize - 1);
    }
    if (phone.isNotEmpty) {
      return client
          .from('products')
          .select()
          .eq('farmer_phone', phone)
          .eq('status', 'available')
          .order('created_at', ascending: false)
          .range(offset, offset + _pageSize - 1);
    }
    throw StateError('Seller catalog is unavailable for this listing.');
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
      _loadMoreError = null;
      _hasMore = true;
    });
    try {
      final List<dynamic> rows = await _fetchPage(0);
      if (!mounted) return;
      setState(() {
        _products = rows
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromJson)
            .toList();
        _hasMore = rows.length == _pageSize;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          error,
          fallback: 'Seller listings could not be loaded. Please try again.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final List<dynamic> rows = await _fetchPage(_products.length);
      final List<ProductModel> next = rows
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
      if (!mounted) return;
      setState(() {
        _products = <ProductModel>[..._products, ...next];
        _hasMore = next.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _loadMoreError = friendlyErrorMessage(
          error,
          fallback:
              'More seller listings could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.sellerName.trim().isEmpty
        ? 'Seller catalog'
        : '${widget.sellerName.trim()}’s listings';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _buildMessage(
                'Could not load this catalog',
                _error!,
                _loadProducts,
              )
            : _products.isEmpty
            ? _buildMessage(
                'No active listings',
                'This seller has no other available listings right now.',
              )
            : RefreshIndicator(
                onRefresh: _loadProducts,
                child: ScrollEdgeButtons(
                  controller: _scrollController,
                  bottomOffset: 20,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (ScrollNotification notification) {
                      if (notification.metrics.axis == Axis.vertical &&
                          notification.metrics.extentAfter < 450) {
                        _loadMore();
                      }
                      return false;
                    },
                    child: GridView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.75,
                          ),
                      itemCount:
                          _products.length +
                          (_hasMore || _loadMoreError != null ? 1 : 0),
                      itemBuilder: (BuildContext context, int index) {
                        if (index == _products.length) {
                          return Center(
                            child: _loadingMore
                                ? const CircularProgressIndicator()
                                : TextButton(
                                    onPressed: _loadMore,
                                    child: Text(
                                      _loadMoreError == null
                                          ? 'Load more listings'
                                          : 'Retry loading listings',
                                    ),
                                  ),
                          );
                        }
                        final ProductModel product = _products[index];
                        return ProductCard(
                          product: product,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ProductDetailsScreen(product: product),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildMessage(
    String title,
    String message, [
    Future<void> Function()? onRetry,
  ]) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: AppColors.primaryText,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: AppColors.secondaryText),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
