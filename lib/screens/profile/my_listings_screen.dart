import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/product_card.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../auth/sign_in_screen.dart';
import '../market/product_details_screen.dart';
import '../post/post_screen.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  static const int _pageSize = 30;

  final ScrollController _scrollController = ScrollController();
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _loadMoreError;
  List<ProductModel> _myProducts = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final market = context.read<MarketProvider>();
    if (!auth.isSignedIn) return;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _hasMore = true;
      _error = null;
      _loadMoreError = null;
    });
    try {
      final user = auth.user!;
      final String phone = user.phone.trim();
      final List<dynamic> rows = await _fetchPage(user, 0);
      final List<ProductModel> fetched = rows
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
      // Fallback: filter from market provider if direct query returns empty due to schema differences.
      final List<ProductModel> fallback = phone.isEmpty
          ? const <ProductModel>[]
          : market.allProducts.where((p) => p.farmerPhone == phone).toList();
      if (!mounted) return;
      setState(() {
        _myProducts = fetched.isNotEmpty ? fetched : fallback;
        _hasMore = fetched.length == _pageSize;
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = friendlyErrorMessage(
          e,
          fallback: 'Your listings could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<dynamic>> _fetchPage(AppUser user, int offset) async {
    final client = Supabase.instance.client;
    try {
      return await client
          .from('products')
          .select()
          .eq('farmer_id', user.id)
          .order('created_at', ascending: false)
          .range(offset, offset + _pageSize - 1);
    } catch (_) {
      final String phone = user.phone.trim();
      if (phone.isEmpty) rethrow;
      return await client
          .from('products')
          .select()
          .eq('farmer_phone', phone)
          .order('created_at', ascending: false)
          .range(offset, offset + _pageSize - 1);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final AppUser? user = context.read<AuthProvider>().user;
    if (user == null) return;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final List<dynamic> rows = await _fetchPage(user, _myProducts.length);
      final List<ProductModel> next = rows
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
      if (!mounted) return;
      setState(() {
        _myProducts = <ProductModel>[..._myProducts, ...next];
        _hasMore = next.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _loadMoreError = friendlyErrorMessage(
          error,
          fallback: 'More listings could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _deleteListing(ProductModel product) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this listing?'),
        content: const Text(
          'It will be removed from the marketplace. This action cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'delete_my_listing',
        params: <String, dynamic>{'p_listing_id': product.id},
      );
      if (!mounted) return;
      _myProducts.removeWhere((item) => item.id == product.id);
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing deleted.')),
      );
    } catch (error) {
      debugPrint('Could not delete listing: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(
            error,
            fallback: 'The listing could not be deleted. Please try again.',
          )),
        ),
      );
    }
  }

  Future<void> _editListing(ProductModel product) async {
    final bool? updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => PostScreen(product: product)),
    );
    if (updated == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('My Listings')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          top: false,
          child: !auth.isSignedIn
              ? _buildSignInPrompt(context)
              : _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _buildMessage('Could not load listings', _error!, action: _load)
              : _myProducts.isEmpty
              ? _buildMessage(
                  'No listings yet',
                  'Products you publish will appear here so you can track and manage them.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ScrollEdgeButtons(
                    controller: _scrollController,
                    bottomOffset: 104,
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
                            _myProducts.length +
                            (_hasMore || _loadMoreError != null ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _myProducts.length) {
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
                          final product = _myProducts[index];
                          return Stack(
                            children: [
                              Positioned.fill(
                                child: ProductCard(
                                  product: product,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProductDetailsScreen(
                                        product: product,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Material(
                                      color: AppColors.white,
                                      shape: const CircleBorder(),
                                      elevation: 3,
                                      child: IconButton(
                                        tooltip: 'Delete listing',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _deleteListing(product),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: AppColors.errorRed,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Material(
                                      color: AppColors.white,
                                      shape: const CircleBorder(),
                                      elevation: 3,
                                      child: IconButton(
                                        tooltip: 'Edit listing',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _editListing(product),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          color: AppColors.deepForestGreen,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSignInPrompt(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 48,
                color: AppColors.primaryGreen,
              ),
              const SizedBox(height: 12),
              Text(
                'Sign in to view your listings',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Manage products and services you have posted to the marketplace.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SignInScreen()),
                ),
                child: const Text('Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(
    String title,
    String subtitle, {
    Future<void> Function()? action,
  }) {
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
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: GoogleFonts.inter(color: AppColors.secondaryText),
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(onPressed: action, child: const Text('Retry')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
