import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/product_model.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../utils/screenshot_sharer.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/product_card.dart';
import '../../widgets/product_image.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../../widgets/sms_fallback_button.dart';
import '../../utils/friendly_error.dart';
import 'product_details_screen.dart';
import '../profile/saved_items_screen.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

enum _MarketViewMode { card, table, thumbnail, list }

class _MarketScreenState extends State<MarketScreen> {
  late final TextEditingController _searchController;
  final GlobalKey _screenshotKey = GlobalKey();
  final ScrollController _productsScrollController = ScrollController();
  _MarketViewMode _viewMode = _MarketViewMode.card;
  bool _isSearchPanelExpanded = true;

  @override
  void initState() {
    super.initState();
    final MarketProvider provider = context.read<MarketProvider>();
    _searchController = TextEditingController(text: provider.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _productsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        key: _screenshotKey,
        child: SafeArea(
          top: false,
          child: Consumer<MarketProvider>(
            builder: (context, marketProvider, child) {
              final AppSettingsProvider settings = context
                  .watch<AppSettingsProvider>();
              final bool hasNoResults =
                  !marketProvider.isLoading &&
                  marketProvider.errorMessage == null &&
                  marketProvider.products.isEmpty;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Marketplace',
                                style: GoogleFonts.poppins(
                                  color: AppColors.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${marketProvider.products.length} listings',
                              style: GoogleFonts.inter(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Saved listings',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const SavedItemsScreen(),
                                  ),
                                );
                              },
                              icon: Icon(
                                marketProvider.savedIds.isEmpty
                                    ? Icons.bookmark_border
                                    : Icons.bookmark,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            // ── REFRESH BUTTON (FIXED ASYNC) ──
                            IconButton(
                              tooltip: 'Refresh marketplace',
                              onPressed: () async {
                                final AppSettingsProvider settingsProvider =
                                    context.read<AppSettingsProvider>();
                                await marketProvider.fetchProducts();
                                await settingsProvider.loadSettings();
                              },
                              icon: const Icon(
                                Icons.refresh,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Share marketplace screenshot',
                              onPressed: _captureAndShareScreenshot,
                              icon: const Icon(
                                Icons.screenshot_monitor_outlined,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        GlassContainer(
                          borderRadius: 12,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          onTap: () => setState(
                            () => _isSearchPanelExpanded =
                                !_isSearchPanelExpanded,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search,
                                size: 18,
                                color: AppColors.primaryGreen,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Search, sort & filters',
                                  style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (marketProvider.hasActiveFilters)
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryGreen,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              Icon(
                                _isSearchPanelExpanded
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                color: AppColors.primaryGreen,
                              ),
                            ],
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeInOut,
                          alignment: Alignment.topCenter,
                          child: _isSearchPanelExpanded
                              ? Column(
                                  children: [
                                    const SizedBox(height: 4),
                                    GlassContainer(
                                      borderRadius: 12,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.search,
                                            size: 18,
                                            color: AppColors.primaryGreen,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: TextField(
                                              controller: _searchController,
                                              onChanged:
                                                  marketProvider.setSearchQuery,
                                              style: const TextStyle(
                                                color: AppColors.textPrimary,
                                                fontSize: 14,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                hintText:
                                                    'Search listings, location, seller...',
                                                hintStyle: TextStyle(
                                                  color:
                                                      AppColors.secondaryText,
                                                  fontSize: 13,
                                                ),
                                                border: InputBorder.none,
                                              ),
                                            ),
                                          ),
                                          if (marketProvider
                                              .searchQuery
                                              .isNotEmpty)
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 36,
                                                    height: 36,
                                                  ),
                                              onPressed: () {
                                                _searchController.clear();
                                                marketProvider.setSearchQuery(
                                                  '',
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.close,
                                                size: 18,
                                                color: AppColors.textSecondary,
                                              ),
                                              tooltip: 'Clear search',
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: GlassContainer(
                                            borderRadius: 12,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            child: DropdownButtonHideUnderline(
                                              child:
                                                  DropdownButton<
                                                    MarketSortOption
                                                  >(
                                                    value: marketProvider
                                                        .sortOption,
                                                    isExpanded: true,
                                                    itemHeight: 48,
                                                    dropdownColor:
                                                        AppColors.white,
                                                    iconEnabledColor:
                                                        AppColors.primaryGreen,
                                                    style: GoogleFonts.inter(
                                                      color:
                                                          AppColors.textPrimary,
                                                      fontSize: 13,
                                                    ),
                                                    onChanged:
                                                        (
                                                          MarketSortOption?
                                                          value,
                                                        ) {
                                                          if (value == null) {
                                                            return;
                                                          }
                                                          marketProvider
                                                              .setSortOption(
                                                                value,
                                                              );
                                                        },
                                                    items: MarketSortOption
                                                        .values
                                                        .map(
                                                          (
                                                            MarketSortOption
                                                            option,
                                                          ) =>
                                                              DropdownMenuItem<
                                                                MarketSortOption
                                                              >(
                                                                value: option,
                                                                child: Text(
                                                                  _sortLabel(
                                                                    option,
                                                                  ),
                                                                ),
                                                              ),
                                                        )
                                                        .toList(),
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        GlassContainer(
                                          borderRadius: 12,
                                          padding: const EdgeInsets.all(8),
                                          onTap: () => _openFiltersSheet(
                                            context,
                                            marketProvider,
                                          ),
                                          child: const Icon(
                                            Icons.tune,
                                            size: 20,
                                            color: AppColors.primaryGreen,
                                          ),
                                        ),
                                        if (marketProvider.hasActiveFilters)
                                          GlassContainer(
                                            borderRadius: 12,
                                            padding: const EdgeInsets.all(8),
                                            onTap: () {
                                              _searchController.clear();
                                              marketProvider.clearFilters();
                                            },
                                            child: const Icon(
                                              Icons.refresh,
                                              size: 20,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Browse categories',
                                      style: GoogleFonts.inter(
                                        color: AppColors.textPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: SizedBox(
                                            height: 32,
                                            child: ClipRect(
                                              child: ListView.separated(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                itemCount: marketProvider
                                                    .availableCategories
                                                    .length,
                                                separatorBuilder: (_, __) =>
                                                    const SizedBox(width: 5),
                                                itemBuilder: (context, index) {
                                                  final String
                                                  category = marketProvider
                                                      .availableCategories[index];
                                                  final bool selected =
                                                      marketProvider
                                                          .selectedCategory ==
                                                      category;
                                                  return ChoiceChip(
                                                    label: Text(category),
                                                    selected: selected,
                                                    onSelected: (_) =>
                                                        marketProvider
                                                            .setCategory(
                                                              category,
                                                            ),
                                                    labelStyle:
                                                        GoogleFonts.inter(
                                                          color: selected
                                                              ? Colors.white
                                                              : AppColors
                                                                    .textPrimary,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                    selectedColor:
                                                        AppColors.primaryGreen,
                                                    backgroundColor: Colors
                                                        .white
                                                        .withValues(
                                                          alpha: 0.08,
                                                        ),
                                                    side: const BorderSide(
                                                      color:
                                                          AppColors.glassBorder,
                                                    ),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                        ),
                                                    showCheckmark: false,
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        SizedBox(
                                          width: 112,
                                          height: 32,
                                          child: _buildViewModeToggle(),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    SizedBox(
                                      height: 30,
                                      child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        children: [
                                          _buildQuickFilterChip(
                                            label: 'Fresh today',
                                            selected:
                                                marketProvider.showNewTodayOnly,
                                            onSelected: (_) => marketProvider
                                                .toggleNewTodayOnly(),
                                          ),
                                          const SizedBox(width: 6),
                                          _buildQuickFilterChip(
                                            label: 'With photos',
                                            selected: marketProvider
                                                .showWithPhotosOnly,
                                            onSelected: (_) => marketProvider
                                                .toggleWithPhotosOnly(),
                                          ),
                                          const SizedBox(width: 6),
                                          _buildQuickFilterChip(
                                            label: 'Value picks',
                                            selected: marketProvider
                                                .showBudgetDealsOnly,
                                            onSelected: (_) => marketProvider
                                                .toggleBudgetDealsOnly(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (_hasSecondaryFilters(marketProvider))
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            if (marketProvider
                                                    .selectedLocation !=
                                                'All')
                                              _ActiveFilterChip(
                                                label:
                                                    'Location: ${marketProvider.selectedLocation}',
                                                onRemove: () => marketProvider
                                                    .setLocation('All'),
                                              ),
                                            if (marketProvider.selectedSource !=
                                                'All')
                                              _ActiveFilterChip(
                                                label:
                                                    'Source: ${marketProvider.selectedSource}',
                                                onRemove: () => marketProvider
                                                    .setSource('All'),
                                              ),
                                            if (marketProvider
                                                    .selectedDateRange !=
                                                null)
                                              _ActiveFilterChip(
                                                label:
                                                    'Dates: ${DateFormat('MMM d').format(marketProvider.selectedDateRange!.start)} – ${DateFormat('MMM d').format(marketProvider.selectedDateRange!.end)}',
                                                onRemove: () => marketProvider
                                                    .setDateRange(null),
                                              ),
                                            if (marketProvider.minPrice !=
                                                    null ||
                                                marketProvider.maxPrice != null)
                                              _ActiveFilterChip(
                                                label: _priceRangeLabel(
                                                  marketProvider.minPrice,
                                                  marketProvider.maxPrice,
                                                ),
                                                onRemove: () => marketProvider
                                                    .setPriceRange(null, null),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  if (settings.smsGatewayNumber != null &&
                      settings.smsMarketplaceCommand != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: SmsFallbackButton(
                        gatewayNumber: settings.smsGatewayNumber!,
                        command: settings.smsMarketplaceCommand!,
                      ),
                    )
                  else if (settings.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: Text(
                        settings.errorMessage!,
                        style: GoogleFonts.inter(
                          color: AppColors.errorRed,
                          fontSize: 12,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (marketProvider.recentlyViewedProducts.isNotEmpty)
                    _buildRecentlyViewedStrip(marketProvider),
                  Expanded(
                    child: marketProvider.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryGreen,
                            ),
                          )
                        : marketProvider.errorMessage != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Error: ${marketProvider.errorMessage}',
                                style: const TextStyle(color: Colors.redAccent),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : hasNoResults
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: GlassContainer(
                                borderRadius: 24,
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.search_off,
                                      size: 44,
                                      color: AppColors.primaryGreen,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      marketProvider.hasActiveFilters ||
                                              marketProvider
                                                  .searchQuery
                                                  .isNotEmpty
                                          ? 'No products match your search/filters.'
                                          : 'No products available.',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        color: AppColors.textPrimary,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Pull down to refresh',
                                      style: GoogleFonts.inter(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (marketProvider.hasActiveFilters ||
                                        marketProvider
                                            .searchQuery
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      TextButton(
                                        onPressed: () {
                                          _searchController.clear();
                                          marketProvider.clearFilters();
                                        },
                                        child: const Text(
                                          'Clear search & filters',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => marketProvider.fetchProducts(),
                            child: ScrollEdgeButtons(
                              controller: _productsScrollController,
                              bottomOffset: 104,
                              child: NotificationListener<ScrollNotification>(
                                onNotification:
                                    (ScrollNotification notification) {
                                      if (notification.metrics.axis ==
                                              Axis.vertical &&
                                          notification.metrics.extentAfter <
                                              500) {
                                        marketProvider.loadMoreProducts();
                                      }
                                      return false;
                                    },
                                child: _buildProductsView(marketProvider),
                              ),
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ── FIXED: guards match the context being used ──
  Future<void> _captureAndShareScreenshot() async {
    final BuildContext currentContext = context;
    try {
      // Wait for the next frame to ensure the RepaintBoundary is painted
      await WidgetsBinding.instance.endOfFrame;

      // Slight delay for Web to ensure everything is rendered
      if (kIsWeb) {
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // Guard the SAME context we are about to use
      if (!currentContext.mounted) return;

      await captureAndShareScreenshot(
        context: currentContext,
        boundaryKey: _screenshotKey,
        fileName: 'marketplace-${DateTime.now().millisecondsSinceEpoch}.png',
        text: 'Marketplace listings from Buy From Lango',
      );
    } catch (error) {
      // State.mounted guards State.context (used by ScaffoldMessenger.of)
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback:
                  'The screenshot could not be created. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Widget _buildViewModeToggle() {
    Widget button({
      required _MarketViewMode mode,
      required IconData icon,
      required String tooltip,
    }) {
      final bool selected = _viewMode == mode;
      return Expanded(
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _viewMode = mode),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primaryGreen.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? AppColors.primaryGreen : Colors.transparent,
                ),
              ),
              child: Icon(
                icon,
                size: 17,
                color: selected
                    ? AppColors.primaryGreen
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return GlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          button(
            mode: _MarketViewMode.card,
            icon: Icons.grid_view_rounded,
            tooltip: 'Card view',
          ),
          const SizedBox(width: 2),
          button(
            mode: _MarketViewMode.table,
            icon: Icons.table_rows_outlined,
            tooltip: 'Table view',
          ),
          const SizedBox(width: 2),
          button(
            mode: _MarketViewMode.thumbnail,
            icon: Icons.view_comfy_alt_outlined,
            tooltip: 'Thumbnail view',
          ),
          const SizedBox(width: 2),
          button(
            mode: _MarketViewMode.list,
            icon: Icons.view_list_outlined,
            tooltip: 'List view',
          ),
        ],
      ),
    );
  }

  Widget _buildRecentlyViewedStrip(MarketProvider marketProvider) {
    final List<ProductModel> recent = marketProvider.recentlyViewedProducts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Recently viewed',
            style: GoogleFonts.poppins(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final ProductModel product = recent[index];
                return InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProductDetailsScreen(product: product),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: GlassContainer(
                    borderRadius: 12,
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      width: 220,
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(12),
                            ),
                            child: SizedBox(
                              width: 82,
                              height: 82,
                              child: ProductImage(
                                product: product,
                                width: 82,
                                height: 82,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      color: AppColors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${product.pricePerKg.toStringAsFixed(0)} UGX',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: AppColors.primaryGreen,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    product.displayLocation,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: AppColors.secondaryText,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selectedColor: AppColors.primaryGreen.withValues(alpha: 0.18),
      checkmarkColor: AppColors.primaryGreen,
      side: const BorderSide(color: AppColors.glassBorder),
      labelStyle: GoogleFonts.inter(
        fontWeight: FontWeight.w600,
        fontSize: 12,
        color: AppColors.textPrimary,
      ),
    );
  }

  void _openProduct(ProductModel product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProductDetailsScreen(product: product),
      ),
    );
  }

  Widget _buildProductsView(MarketProvider marketProvider) {
    final products = marketProvider.products;
    final int footerCount =
        marketProvider.hasMoreProducts ||
            marketProvider.isLoadingMore ||
            marketProvider.loadMoreError != null
        ? 1
        : 0;
    switch (_viewMode) {
      case _MarketViewMode.card:
        return GridView.builder(
          controller: _productsScrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.75,
          ),
          itemCount: products.length + footerCount,
          itemBuilder: (context, index) {
            if (index >= products.length) {
              return _buildLoadMoreFooter(marketProvider);
            }
            final product = products[index];
            return ProductCard(
              product: product,
              onTap: () => _openProduct(product),
            );
          },
        );
      case _MarketViewMode.thumbnail:
        return GridView.builder(
          controller: _productsScrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.72,
          ),
          itemCount: products.length + footerCount,
          itemBuilder: (context, index) {
            if (index >= products.length) {
              return _buildLoadMoreFooter(marketProvider);
            }
            final product = products[index];
            return GestureDetector(
              onTap: () => _openProduct(product),
              child: GlassContainer(
                borderRadius: 14,
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: double.infinity,
                          child: ProductImage(product: product),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${product.pricePerKg.toStringAsFixed(0)} UGX',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      case _MarketViewMode.list:
        return ListView.separated(
          controller: _productsScrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: products.length + footerCount,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index >= products.length) {
              return _buildLoadMoreFooter(marketProvider);
            }
            final product = products[index];
            return GlassContainer(
              borderRadius: 16,
              padding: const EdgeInsets.all(10),
              onTap: () => _openProduct(product),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: ProductImage(product: product),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.pricePerKg.toStringAsFixed(0)} UGX | ${product.quantity} ${product.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.category} | ${product.displayLocation}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('yyyy-MM-dd').format(product.createdAt),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.secondaryText,
                  ),
                ],
              ),
            );
          },
        );
      case _MarketViewMode.table:
        return ListView(
          controller: _productsScrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            GlassContainer(
              borderRadius: 16,
              padding: const EdgeInsets.all(8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  showCheckboxColumn: false,
                  headingTextStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                    fontSize: 12,
                  ),
                  dataTextStyle: GoogleFonts.inter(
                    color: AppColors.primaryText,
                    fontSize: 12,
                  ),
                  columnSpacing: 18,
                  columns: const [
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('Category')),
                    DataColumn(label: Text('Price (UGX)')),
                    DataColumn(label: Text('Qty')),
                    DataColumn(label: Text('Location')),
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Source')),
                  ],
                  rows: products.map((product) {
                    return DataRow(
                      onSelectChanged: (_) => _openProduct(product),
                      cells: [
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: Text(
                              product.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DataCell(Text(product.category)),
                        DataCell(Text(product.pricePerKg.toStringAsFixed(0))),
                        DataCell(Text('${product.quantity} ${product.unit}')),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 140),
                            child: Text(
                              product.displayLocation,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            DateFormat('yyyy-MM-dd').format(product.createdAt),
                          ),
                        ),
                        DataCell(Text(product.source)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildLoadMoreFooter(MarketProvider provider) {
    if (provider.isLoadingMore) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Center(
      child: TextButton(
        onPressed: provider.loadMoreProducts,
        child: Text(
          provider.loadMoreError == null
              ? 'Load more listings'
              : 'Retry loading listings',
        ),
      ),
    );
  }

  bool _hasSecondaryFilters(MarketProvider provider) {
    return provider.selectedLocation != 'All' ||
        provider.selectedSource != 'All' ||
        provider.selectedDateRange != null ||
        provider.minPrice != null ||
        provider.maxPrice != null;
  }

  String _priceRangeLabel(double? min, double? max) {
    if (min != null && max != null) {
      return 'UGX ${min.toStringAsFixed(0)}–${max.toStringAsFixed(0)}';
    }
    if (min != null) return 'UGX ${min.toStringAsFixed(0)}+';
    return 'Up to UGX ${max!.toStringAsFixed(0)}';
  }

  String _sortLabel(MarketSortOption option) {
    switch (option) {
      case MarketSortOption.newest:
        return 'Newest first';
      case MarketSortOption.oldest:
        return 'Oldest first';
      case MarketSortOption.priceLowHigh:
        return 'Price: Low to High';
      case MarketSortOption.priceHighLow:
        return 'Price: High to Low';
      case MarketSortOption.nameAz:
        return 'Name: A to Z';
    }
  }

  Future<void> _openFiltersSheet(
    BuildContext context,
    MarketProvider provider,
  ) async {
    String tempLocation = provider.selectedLocation;
    String tempSource = provider.selectedSource;
    DateTimeRange? tempDateRange = provider.selectedDateRange;
    String tempMinPrice = provider.minPrice?.toStringAsFixed(0) ?? '';
    String tempMaxPrice = provider.maxPrice?.toStringAsFixed(0) ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            final List<String> locations = provider.availableLocations;
            final List<String> sources = provider.availableSources;
            if (!locations.contains(tempLocation)) tempLocation = 'All';
            if (!sources.contains(tempSource)) tempSource = 'All';

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                top: 16,
              ),
              child: GlassContainer(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Filters',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildSheetDropdown(
                        label: 'Location',
                        value: tempLocation,
                        items: locations,
                        onChanged: (String? value) {
                          if (value == null) return;
                          setModalState(() => tempLocation = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildSheetDropdown(
                        label: 'Source',
                        value: tempSource,
                        items: sources,
                        onChanged: (String? value) {
                          if (value == null) return;
                          setModalState(() => tempSource = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final DateTime now = DateTime.now();
                                final DateTime initial =
                                    tempDateRange?.start ??
                                    now.subtract(const Duration(days: 7));
                                final DateTime? picked = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: initial,
                                  firstDate: DateTime(now.year - 5),
                                  lastDate:
                                      tempDateRange?.end ??
                                      DateTime(now.year + 1),
                                  builder: (context, child) => Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.dark(
                                        primary: AppColors.harvestYellow,
                                        onPrimary: AppColors.primaryText,
                                        surface: Color(0xFF0D2014),
                                        onSurface: Colors.white,
                                      ),
                                    ),
                                    child: child!,
                                  ),
                                );
                                if (picked != null && sheetContext.mounted) {
                                  setModalState(() {
                                    final DateTime end =
                                        tempDateRange?.end ?? picked;
                                    tempDateRange = DateTimeRange(
                                      start: picked,
                                      end: picked.isAfter(end) ? picked : end,
                                    );
                                  });
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(
                                  color: AppColors.glassBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              icon: const Icon(Icons.calendar_today_outlined),
                              label: Text(
                                tempDateRange == null
                                    ? 'Start date'
                                    : DateFormat(
                                        'MMM d, yyyy',
                                      ).format(tempDateRange!.start),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final DateTime now = DateTime.now();
                                final DateTime initial =
                                    tempDateRange?.end ?? now;
                                final DateTime? picked = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: initial,
                                  firstDate:
                                      tempDateRange?.start ??
                                      DateTime(now.year - 5),
                                  lastDate: DateTime(now.year + 1),
                                  builder: (context, child) => Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.dark(
                                        primary: AppColors.harvestYellow,
                                        onPrimary: AppColors.primaryText,
                                        surface: Color(0xFF0D2014),
                                        onSurface: Colors.white,
                                      ),
                                    ),
                                    child: child!,
                                  ),
                                );
                                if (picked != null && sheetContext.mounted) {
                                  setModalState(() {
                                    final DateTime start =
                                        tempDateRange?.start ?? picked;
                                    tempDateRange = DateTimeRange(
                                      start: picked.isBefore(start)
                                          ? picked
                                          : start,
                                      end: picked,
                                    );
                                  });
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(
                                  color: AppColors.glassBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              icon: const Icon(Icons.event_outlined),
                              label: Text(
                                tempDateRange == null
                                    ? 'End date'
                                    : DateFormat(
                                        'MMM d, yyyy',
                                      ).format(tempDateRange!.end),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (tempDateRange != null) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () =>
                                  setModalState(() => tempDateRange = null),
                              icon: const Icon(
                                Icons.clear,
                                color: AppColors.textSecondary,
                              ),
                              tooltip: 'Clear dates',
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: tempMinPrice,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Minimum price (UGX)',
                                hintText: 'No minimum',
                                prefixIcon: Icon(Icons.south_west),
                              ),
                              onChanged: (String value) => tempMinPrice = value,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              initialValue: tempMaxPrice,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Maximum price (UGX)',
                                hintText: 'No maximum',
                                prefixIcon: Icon(Icons.north_east),
                              ),
                              onChanged: (String value) => tempMaxPrice = value,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                _searchController.clear();
                                provider.clearFilters();
                                Navigator.pop(sheetContext);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(
                                  color: AppColors.glassBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              child: const Text('Clear all'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final String minText = tempMinPrice.trim();
                                final String maxText = tempMaxPrice.trim();
                                final double? minValue = minText.isEmpty
                                    ? null
                                    : double.tryParse(minText);
                                final double? maxValue = maxText.isEmpty
                                    ? null
                                    : double.tryParse(maxText);
                                if ((minText.isNotEmpty && minValue == null) ||
                                    (maxText.isNotEmpty && maxValue == null) ||
                                    (minValue != null &&
                                        (!minValue.isFinite || minValue < 0)) ||
                                    (maxValue != null &&
                                        (!maxValue.isFinite || maxValue < 0)) ||
                                    (minValue != null &&
                                        maxValue != null &&
                                        minValue > maxValue)) {
                                  ScaffoldMessenger.of(
                                    sheetContext,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Enter a valid price range.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                provider.setLocation(tempLocation);
                                provider.setSource(tempSource);
                                provider.setDateRange(tempDateRange);
                                provider.setPriceRange(minValue, maxValue);
                                Navigator.pop(sheetContext);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primaryGreen,
                                foregroundColor: Colors.black87,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              child: const Text(
                                'Apply filters',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSheetDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey<String>('$label-$value'),
      initialValue: value,
      items: items
          .map(
            (String item) =>
                DropdownMenuItem<String>(value: item, child: Text(item)),
          )
          .toList(),
      onChanged: onChanged,
      dropdownColor: AppColors.white,
      iconEnabledColor: AppColors.primaryGreen,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primaryGreen),
        ),
      ),
    );
  }
}

class _ActiveFilterChip extends StatelessWidget {
  const _ActiveFilterChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(
              Icons.close,
              size: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
