import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_model.dart';
import '../utils/friendly_error.dart';

enum MarketSortOption { newest, oldest, priceLowHigh, priceHighLow, nameAz }

class MarketProvider extends ChangeNotifier {
  MarketProvider() {
    _restoreLocalState();
    fetchProducts();
  }

  static const String _savedIdsPrefsKey = 'market_saved_product_ids';
  static const String _recentIdsPrefsKey = 'market_recent_product_ids';
  static const String _hiddenIdsPrefsKey = 'market_hidden_product_ids';
  static const String _blockedSellersPrefsKey = 'market_blocked_seller_keys';
  static const int _recentLimit = 12;
  static const int _productPageSize = 40;

  final SupabaseClient supabase = Supabase.instance.client;

  List<ProductModel> _allProducts = <ProductModel>[];
  Map<String, Map<String, List<double>>> _priceHistory =
      <String, Map<String, List<double>>>{};
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMoreProducts = true;
  String? _errorMessage;
  String? _loadMoreError;

  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedLocation = 'All';
  String _selectedSource = 'All';
  DateTimeRange? _selectedDateRange;
  double? _minPrice;
  double? _maxPrice;
  MarketSortOption _sortOption = MarketSortOption.newest;

  bool _showNewTodayOnly = false;
  bool _showWithPhotosOnly = false;
  bool _showBudgetDealsOnly = false;

  Set<String> _savedIds = <String>{};
  List<String> _recentIds = <String>[];
  Set<String> _hiddenProductIds = <String>{};
  Set<String> _blockedSellerKeys = <String>{};

  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreProducts => _hasMoreProducts;
  String? get errorMessage => _errorMessage;
  String? get loadMoreError => _loadMoreError;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  String get selectedLocation => _selectedLocation;
  String get selectedSource => _selectedSource;
  DateTimeRange? get selectedDateRange => _selectedDateRange;
  double? get minPrice => _minPrice;
  double? get maxPrice => _maxPrice;
  MarketSortOption get sortOption => _sortOption;

  bool get showNewTodayOnly => _showNewTodayOnly;
  bool get showWithPhotosOnly => _showWithPhotosOnly;
  bool get showBudgetDealsOnly => _showBudgetDealsOnly;

  Set<String> get savedIds => Set<String>.unmodifiable(_savedIds);
  List<String> get recentIds => List<String>.unmodifiable(_recentIds);
  Set<String> get hiddenProductIds =>
      Set<String>.unmodifiable(_hiddenProductIds);
  Set<String> get blockedSellerKeys =>
      Set<String>.unmodifiable(_blockedSellerKeys);

  List<ProductModel> get allProducts =>
      List<ProductModel>.unmodifiable(_allProducts);

  Map<String, Map<String, List<double>>> get priceHistory =>
      Map<String, Map<String, List<double>>>.unmodifiable(
        <String, Map<String, List<double>>>{
          for (final MapEntry<String, Map<String, List<double>>> entry
              in _priceHistory.entries)
            entry.key: Map<String, List<double>>.unmodifiable(entry.value),
        },
      );

  List<ProductModel> get mostViewedProducts {
    final List<ProductModel> result = _allProducts.where(_isVisible).toList()
      ..sort((a, b) {
        final int views = b.viewCount.compareTo(a.viewCount);
        if (views != 0) return views;
        return b.createdAt.compareTo(a.createdAt);
      });
    return result.take(6).toList();
  }

  List<ProductModel> get mostRecentProducts {
    final List<ProductModel> result = _allProducts.where(_isVisible).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result.take(6).toList();
  }

  String sellerKeyFor(ProductModel product) {
    final String phone = product.farmerPhone.trim();
    if (phone.isNotEmpty) return 'phone:$phone';
    final String name = product.sellerName.trim().toLowerCase();
    if (name.isNotEmpty) return 'name:$name';
    return 'listing:${product.id}';
  }

  bool isHidden(String productId) => _hiddenProductIds.contains(productId);

  bool isSellerBlocked(ProductModel product) =>
      _blockedSellerKeys.contains(sellerKeyFor(product));

  bool _isVisible(ProductModel product) {
    if (_hiddenProductIds.contains(product.id)) return false;
    if (_blockedSellerKeys.contains(sellerKeyFor(product))) return false;
    return true;
  }

  List<ProductModel> get products {
    Iterable<ProductModel> filtered = _allProducts.where(_isVisible);

    final String query = _searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((ProductModel product) {
        final String dateText =
            '${product.createdAt.year}-${product.createdAt.month.toString().padLeft(2, '0')}-${product.createdAt.day.toString().padLeft(2, '0')}';
        final String haystack = <String>[
          product.name,
          product.description,
          product.category,
          product.district,
          product.subcounty,
          product.ward,
          product.displayLocation,
          product.fullLocation,
          product.sellerName,
          product.source,
          product.unit,
          dateText,
        ].join(' ').toLowerCase();
        return haystack.contains(query);
      });
    }

    if (_selectedCategory != 'All') {
      filtered = filtered.where(
        (ProductModel product) => product.category == _selectedCategory,
      );
    }

    if (_selectedLocation != 'All') {
      filtered = filtered.where((ProductModel product) {
        final String location = _selectedLocation.toLowerCase();
        return product.district.toLowerCase() == location ||
            product.subcounty.toLowerCase() == location ||
            product.ward.toLowerCase() == location ||
            product.displayLocation.toLowerCase().contains(location);
      });
    }

    if (_selectedSource != 'All') {
      filtered = filtered.where(
        (ProductModel product) => product.source == _selectedSource,
      );
    }

    if (_selectedDateRange != null) {
      final DateTimeRange selected = _selectedDateRange!;
      final DateTime start = DateTime(
        selected.start.year,
        selected.start.month,
        selected.start.day,
      );
      final DateTime endExclusive = DateTime(
        selected.end.year,
        selected.end.month,
        selected.end.day + 1,
      );
      filtered = filtered.where((ProductModel product) {
        final DateTime created = product.createdAt.toLocal();
        return !created.isBefore(start) && created.isBefore(endExclusive);
      });
    }

    if (_minPrice != null) {
      filtered = filtered.where(
        (ProductModel product) => product.pricePerKg >= _minPrice!,
      );
    }

    if (_maxPrice != null) {
      filtered = filtered.where(
        (ProductModel product) => product.pricePerKg <= _maxPrice!,
      );
    }

    if (_showNewTodayOnly) {
      final DateTime now = DateTime.now();
      filtered = filtered.where((ProductModel product) {
        final DateTime created = product.createdAt.toLocal();
        return created.year == now.year &&
            created.month == now.month &&
            created.day == now.day;
      });
    }

    if (_showWithPhotosOnly) {
      filtered = filtered.where(
        (ProductModel product) => (product.imageUrl ?? '').trim().isNotEmpty,
      );
    }

    if (_showBudgetDealsOnly) {
      filtered = filtered.where(isBudgetDeal);
    }

    final List<ProductModel> result = filtered.toList();
    switch (_sortOption) {
      case MarketSortOption.newest:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case MarketSortOption.oldest:
        result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case MarketSortOption.priceLowHigh:
        result.sort((a, b) => a.pricePerKg.compareTo(b.pricePerKg));
        break;
      case MarketSortOption.priceHighLow:
        result.sort((a, b) => b.pricePerKg.compareTo(a.pricePerKg));
        break;
      case MarketSortOption.nameAz:
        result.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
    }

    return result;
  }

  List<String> get availableCategories {
    final Set<String> categories = _allProducts
        .where(_isVisible)
        .map((ProductModel product) => product.category.trim())
        .where((String category) => category.isNotEmpty)
        .toSet();
    final List<String> sorted = categories.toList()..sort();
    return <String>['All', ...sorted];
  }

  List<String> get availableLocations {
    final Set<String> locations = <String>{};
    for (final ProductModel product in _allProducts.where(_isVisible)) {
      for (final String value in <String>[
        product.district,
        product.subcounty,
        product.ward,
      ]) {
        final String trimmed = value.trim();
        if (trimmed.isEmpty || trimmed.toLowerCase() == 'unknown') continue;
        locations.add(trimmed);
      }
    }
    final List<String> sorted = locations.toList()..sort();
    return <String>['All', ...sorted];
  }

  List<String> get availableSources {
    final Set<String> sources = _allProducts
        .where(_isVisible)
        .map((ProductModel product) => product.source.trim())
        .where((String source) => source.isNotEmpty)
        .toSet();
    final List<String> sorted = sources.toList()..sort();
    return <String>['All', ...sorted];
  }

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategory != 'All' ||
      _selectedLocation != 'All' ||
      _selectedSource != 'All' ||
      _selectedDateRange != null ||
      _minPrice != null ||
      _maxPrice != null ||
      _sortOption != MarketSortOption.newest ||
      _showNewTodayOnly ||
      _showWithPhotosOnly ||
      _showBudgetDealsOnly;

  bool isSaved(String productId) => _savedIds.contains(productId);

  bool isNewToday(ProductModel product) {
    final DateTime now = DateTime.now();
    final DateTime created = product.createdAt.toLocal();
    return created.year == now.year &&
        created.month == now.month &&
        created.day == now.day;
  }

  bool isBudgetDeal(ProductModel product) {
    final String category = product.category.trim().toLowerCase();
    if (<String>{'jobs', 'services'}.contains(category)) return false;
    final String unit = product.unit.trim().toLowerCase();
    final List<double> prices =
        _allProducts
            .where(
              (ProductModel candidate) =>
                  _isVisible(candidate) &&
                  candidate.category.trim().toLowerCase() == category &&
                  candidate.unit.trim().toLowerCase() == unit &&
                  candidate.pricePerKg > 0,
            )
            .map((ProductModel candidate) => candidate.pricePerKg)
            .toList()
          ..sort();
    if (prices.isEmpty) return false;
    final int index = (prices.length * 0.35).floor().clamp(
      0,
      prices.length - 1,
    );
    final double threshold = prices[index];
    return threshold > 0 &&
        product.pricePerKg > 0 &&
        product.pricePerKg <= threshold;
  }

  List<ProductModel> get savedProducts {
    if (_savedIds.isEmpty) return const <ProductModel>[];
    final Map<String, ProductModel> byId = <String, ProductModel>{
      for (final ProductModel p in _allProducts.where(_isVisible)) p.id: p,
    };
    final List<ProductModel> result = <ProductModel>[];
    for (final String id in _savedIds) {
      final ProductModel? p = byId[id];
      if (p != null) result.add(p);
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  List<ProductModel> get recentlyViewedProducts {
    if (_recentIds.isEmpty) return const <ProductModel>[];
    final Map<String, ProductModel> byId = <String, ProductModel>{
      for (final ProductModel p in _allProducts.where(_isVisible)) p.id: p,
    };
    final List<ProductModel> result = <ProductModel>[];
    for (final String id in _recentIds) {
      final ProductModel? p = byId[id];
      if (p != null) result.add(p);
    }
    return result;
  }

  Future<void> markViewed(String productId) async {
    final String id = productId.trim();
    if (id.isEmpty) return;

    try {
      await supabase.rpc(
        'record_listing_view',
        params: <String, dynamic>{'p_listing_id': id},
      );
    } catch (_) {}

    _recentIds = <String>[
      id,
      ..._recentIds.where((String recentId) => recentId != id),
    ].take(_recentLimit).toList();
    notifyListeners();
    await _persistRecentIds();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setCategory(String value) {
    _selectedCategory = value;
    notifyListeners();
  }

  void setLocation(String value) {
    _selectedLocation = value;
    notifyListeners();
  }

  void setSource(String value) {
    _selectedSource = value;
    notifyListeners();
  }

  void setDateRange(DateTimeRange? value) {
    _selectedDateRange = value;
    notifyListeners();
  }

  void setPriceRange(double? min, double? max) {
    _minPrice = min;
    _maxPrice = max;
    notifyListeners();
  }

  void setSortOption(MarketSortOption value) {
    _sortOption = value;
    notifyListeners();
  }

  void toggleNewTodayOnly() {
    _showNewTodayOnly = !_showNewTodayOnly;
    notifyListeners();
  }

  void toggleWithPhotosOnly() {
    _showWithPhotosOnly = !_showWithPhotosOnly;
    notifyListeners();
  }

  void toggleBudgetDealsOnly() {
    _showBudgetDealsOnly = !_showBudgetDealsOnly;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = 'All';
    _selectedLocation = 'All';
    _selectedSource = 'All';
    _selectedDateRange = null;
    _minPrice = null;
    _maxPrice = null;
    _sortOption = MarketSortOption.newest;
    _showNewTodayOnly = false;
    _showWithPhotosOnly = false;
    _showBudgetDealsOnly = false;
    notifyListeners();
  }

  Future<void> toggleSaved(String productId) async {
    if (productId.trim().isEmpty) return;
    if (_savedIds.contains(productId)) {
      _savedIds = Set<String>.from(_savedIds)..remove(productId);
    } else {
      _savedIds = Set<String>.from(_savedIds)..add(productId);
    }
    notifyListeners();
    await _persistSavedIds();
  }

  Future<void> hideListing(String productId) async {
    if (productId.trim().isEmpty) return;
    _hiddenProductIds = Set<String>.from(_hiddenProductIds)..add(productId);
    _savedIds = Set<String>.from(_savedIds)..remove(productId);
    _recentIds = List<String>.from(_recentIds)..remove(productId);
    notifyListeners();
    await _persistHiddenIds();
    await _persistSavedIds();
    await _persistRecentIds();
  }

  Future<void> unhideListing(String productId) async {
    if (productId.trim().isEmpty) return;
    _hiddenProductIds = Set<String>.from(_hiddenProductIds)..remove(productId);
    notifyListeners();
    await _persistHiddenIds();
  }

  Future<void> blockSeller(ProductModel product) async {
    final String key = sellerKeyFor(product);
    if (key.trim().isEmpty) return;
    _blockedSellerKeys = Set<String>.from(_blockedSellerKeys)..add(key);
    notifyListeners();
    await _persistBlockedSellers();
  }

  Future<void> unblockSeller(ProductModel product) async {
    final String key = sellerKeyFor(product);
    _blockedSellerKeys = Set<String>.from(_blockedSellerKeys)..remove(key);
    notifyListeners();
    await _persistBlockedSellers();
  }

  Future<void> unblockSellerKey(String key) async {
    if (!_blockedSellerKeys.contains(key)) return;
    _blockedSellerKeys = Set<String>.from(_blockedSellerKeys)..remove(key);
    notifyListeners();
    await _persistBlockedSellers();
  }

  Future<void> clearHiddenListings() async {
    if (_hiddenProductIds.isEmpty) return;
    _hiddenProductIds = <String>{};
    notifyListeners();
    await _persistHiddenIds();
  }

  Future<void> clearBlockedSellers() async {
    if (_blockedSellerKeys.isEmpty) return;
    _blockedSellerKeys = <String>{};
    notifyListeners();
    await _persistBlockedSellers();
  }

  List<ProductModel> get hiddenProducts {
    if (_hiddenProductIds.isEmpty) return const <ProductModel>[];
    final Map<String, ProductModel> byId = <String, ProductModel>{
      for (final ProductModel p in _allProducts) p.id: p,
    };
    final List<ProductModel> result = <ProductModel>[];
    for (final String id in _hiddenProductIds) {
      final ProductModel? p = byId[id];
      if (p != null) result.add(p);
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  String blockedSellerLabel(String key) {
    if (key.startsWith('phone:')) return key.substring('phone:'.length);
    if (key.startsWith('name:')) return key.substring('name:'.length);
    if (key.startsWith('listing:')) {
      return 'Listing ${key.substring('listing:'.length)}';
    }
    return key;
  }

  List<ProductModel> similarProductsFor(ProductModel product, {int limit = 6}) {
    final String id = product.id;
    final String category = product.category.trim().toLowerCase();
    final String district = product.district.trim().toLowerCase();

    final List<ProductModel> visible = _allProducts
        .where(_isVisible)
        .toList(growable: false);

    final List<ProductModel> sameCategory = visible.where((ProductModel p) {
      if (p.id == id) return false;
      return p.category.trim().toLowerCase() == category;
    }).toList();

    sameCategory.sort((a, b) {
      final bool aLocal = a.district.trim().toLowerCase() == district;
      final bool bLocal = b.district.trim().toLowerCase() == district;
      if (aLocal != bLocal) return aLocal ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    if (sameCategory.length >= limit) {
      return sameCategory.take(limit).toList();
    }

    final Set<String> seen = sameCategory.map((p) => p.id).toSet()..add(id);
    final List<ProductModel> fallback =
        visible.where((ProductModel p) => !seen.contains(p.id)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return <ProductModel>[...sameCategory, ...fallback].take(limit).toList();
  }

  double? categoryAveragePrice(String category) {
    final List<double> prices = _allProducts
        .where(
          (ProductModel p) =>
              _isVisible(p) &&
              p.category.trim().toLowerCase() ==
                  category.trim().toLowerCase() &&
              p.pricePerKg > 0,
        )
        .map((ProductModel p) => p.pricePerKg)
        .toList();
    if (prices.isEmpty) return null;
    final double sum = prices.fold(0.0, (double acc, double v) => acc + v);
    return sum / prices.length;
  }

  Future<void> _restoreLocalState() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String>? saved = prefs.getStringList(_savedIdsPrefsKey);
      final List<String>? recent = prefs.getStringList(_recentIdsPrefsKey);
      final List<String>? hidden = prefs.getStringList(_hiddenIdsPrefsKey);
      final List<String>? blocked = prefs.getStringList(
        _blockedSellersPrefsKey,
      );
      _savedIds = <String>{
        ...?saved,
      }.where((String id) => id.isNotEmpty).toSet();
      _recentIds = <String>[
        ...?recent,
      ].where((String id) => id.isNotEmpty).take(_recentLimit).toList();
      _hiddenProductIds = <String>{
        ...?hidden,
      }.where((String id) => id.isNotEmpty).toSet();
      _blockedSellerKeys = <String>{
        ...?blocked,
      }.where((String id) => id.isNotEmpty).toSet();
      notifyListeners();
    } catch (_) {
      // Ignore local persistence errors; marketplace data still works.
    }
  }

  Future<void> _persistSavedIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_savedIdsPrefsKey, _savedIds.toList());
    } catch (_) {}
  }

  Future<void> _persistRecentIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentIdsPrefsKey, _recentIds);
    } catch (_) {}
  }

  Future<void> _persistHiddenIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_hiddenIdsPrefsKey, _hiddenProductIds.toList());
    } catch (_) {}
  }

  Future<void> _persistBlockedSellers() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _blockedSellersPrefsKey,
        _blockedSellerKeys.toList(),
      );
    } catch (_) {}
  }

  Future<void> fetchPriceHistory() async {
    try {
      final List<dynamic> rows = await supabase
          .from('product_price_history')
          .select('product_name, price, price_source, recorded_at')
          .order('recorded_at', ascending: true)
          .limit(500);
      final Map<String, Map<String, List<double>>> history =
          <String, Map<String, List<double>>>{};
      for (final dynamic row in rows) {
        final Map<String, dynamic> value = row as Map<String, dynamic>;
        final String name = value['product_name']?.toString().trim() ?? '';
        final String priceSource =
            ProductModel.priceSources.contains(
              value['price_source']?.toString(),
            )
            ? value['price_source'].toString()
            : 'Farmgate';
        final double price =
            double.tryParse(value['price']?.toString() ?? '') ?? 0;
        if (name.isEmpty || price <= 0) continue;
        final String key = name.toLowerCase();
        history
            .putIfAbsent(key, () => <String, List<double>>{})
            .putIfAbsent(priceSource, () => <double>[])
            .add(price);
      }
      _priceHistory = history;
    } catch (_) {
      _priceHistory = <String, Map<String, List<double>>>{};
    }
  }

  Future<void> fetchProducts() async {
    _isLoading = true;
    _isLoadingMore = false;
    _hasMoreProducts = true;
    _errorMessage = null;
    _loadMoreError = null;
    notifyListeners();

    try {
      final response = await supabase
          .from('products')
          .select()
          .eq('status', 'available')
          .order('created_at', ascending: false)
          .range(0, _productPageSize - 1);

      _allProducts = (response as List)
          .map((json) => ProductModel.fromJson(json as Map<String, dynamic>))
          .toList();
      _hasMoreProducts = _allProducts.length == _productPageSize;
      await fetchPriceHistory();
    } catch (e) {
      _errorMessage = friendlyErrorMessage(
        e,
        fallback: 'We could not load the marketplace. Please try again.',
      );
      debugPrint('Error fetching products: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreProducts() async {
    if (_isLoading || _isLoadingMore || !_hasMoreProducts) return;
    _isLoadingMore = true;
    _loadMoreError = null;
    notifyListeners();
    try {
      final List<dynamic> response = await supabase
          .from('products')
          .select()
          .eq('status', 'available')
          .order('created_at', ascending: false)
          .range(
            _allProducts.length,
            _allProducts.length + _productPageSize - 1,
          );
      final List<ProductModel> nextPage = response
          .map(
            (dynamic row) => ProductModel.fromJson(row as Map<String, dynamic>),
          )
          .toList();
      _allProducts = <ProductModel>[..._allProducts, ...nextPage];
      _hasMoreProducts = nextPage.length == _productPageSize;
    } catch (error) {
      _loadMoreError = friendlyErrorMessage(
        error,
        fallback: 'We could not load more listings. Please try again.',
      );
      debugPrint('Error loading more products: $error');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }
}
