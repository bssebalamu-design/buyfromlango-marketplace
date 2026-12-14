import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../utils/listing_options.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../auth/sign_in_screen.dart';

// ── Data Model for Locations ──
class LocationItem {
  final String id;
  final String name;
  LocationItem({required this.id, required this.name});
}

class PostScreen extends StatefulWidget {
  const PostScreen({super.key, this.product});

  final ProductModel? product;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedImages = <XFile>[];
  final List<Uint8List> _selectedImageBytes = <Uint8List>[];
  final List<String> _existingImageUrls = <String>[];

  String _selectedCategory = 'Crops';
  String _selectedPriceSource = 'Farmgate';
  String _selectedUnit = 'KG';
  bool _isSubmitting = false;
  bool _showPhoneNumber = false;
  bool _acceptGuidelines = false;
  late final bool _isEditing;

  // ── Location State ──
  List<LocationItem> _districts = [];
  List<LocationItem> _subcounties = [];
  List<LocationItem> _wards = [];

  String? _selectedDistrictId;
  String? _selectedSubcountyId;
  String? _selectedWardId;

  // Store names for DB insertion
  String _selectedDistrictName = '';
  String _selectedSubcountyName = '';
  String _selectedWardName = '';

  bool _isLoadingDistricts = true;
  bool _isLoadingSubcounties = false;
  bool _isLoadingWards = false;

  static const List<String> _categories = ListingOptions.categories;

  static const List<String> _units = <String>[
    'KG',
    'Bag',
    'Piece',
    'Litre',
    'Acre',
    'Service',
  ];

  List<String> _unitsForCategory(String category) {
    return switch (category) {
      'Jobs' => const <String>['Day', 'Hour'],
      'Services' => const <String>['Service', 'Acre', 'Day', 'Hour'],
      _ => _units,
    };
  }

  String _defaultUnitForCategory(String category) {
    return switch (category) {
      'Jobs' => 'Day',
      'Services' => 'Service',
      _ => 'KG',
    };
  }

  @override
  void initState() {
    super.initState();
    _loadInitialLocations();

    final ProductModel? product = widget.product;
    _isEditing = product != null;
    if (product == null) return;

    _nameController.text = product.name;
    _descriptionController.text = product.description;
    _priceController.text = product.pricePerKg.toString();
    _quantityController.text = product.quantity;

    // Set initial location names for editing
    _selectedDistrictName = product.district;
    _selectedSubcountyName = product.subcounty;
    _selectedWardName = product.ward;

    _selectedPriceSource =
        ProductModel.priceSources.contains(product.priceSource)
        ? product.priceSource
        : 'Farmgate';
    _selectedCategory = _categories.contains(product.category)
        ? product.category
        : 'Other';
    final List<String> availableUnits = _unitsForCategory(_selectedCategory);
    _selectedUnit = availableUnits.contains(product.unit)
        ? product.unit
        : _defaultUnitForCategory(_selectedCategory);
    _showPhoneNumber = product.showSellerNumber;
    _acceptGuidelines = true;
    _existingImageUrls.addAll(product.galleryImageUrls);
  }

  Future<void> _loadInitialLocations() async {
    try {
      final districts = await _fetchDistricts();
      if (!mounted) return;
      final LocationItem? selectedDistrict = districts
          .where((district) => district.name == _selectedDistrictName)
          .firstOrNull;
      setState(() {
        _districts = districts;
        _isLoadingDistricts = false;
        _selectedDistrictId = selectedDistrict?.id;
      });
      if (selectedDistrict != null) {
        await _loadSubcounties(
          selectedDistrict.id,
          selectedSubcountyName: _selectedSubcountyName,
          selectedWardName: _selectedWardName,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingDistricts = false);
      _showLocationLoadError('districts', error);
    }
  }

  Future<List<LocationItem>> _fetchDistricts() async {
    final List<Map<String, dynamic>> rows = await Supabase.instance.client
        .from('districts')
        .select('id, name')
        .order('name');
    return rows
        .map(
          (row) => LocationItem(
            id: row['id'].toString(),
            name: row['name'] as String,
          ),
        )
        .toList();
  }

  Future<void> _loadSubcounties(
    String districtId, {
    String? selectedSubcountyName,
    String? selectedWardName,
  }) async {
    setState(() {
      _isLoadingSubcounties = true;
      _subcounties = [];
      _wards = [];
      _selectedSubcountyId = null;
      _selectedWardId = null;
      _isLoadingWards = false;
    });

    try {
      final List<Map<String, dynamic>> rows = await Supabase.instance.client
          .from('subcounties')
          .select('id, name')
          .eq('district_id', districtId)
          .order('name');
      final List<LocationItem> data = rows
          .map(
            (row) => LocationItem(
              id: row['id'].toString(),
              name: row['name'] as String,
            ),
          )
          .toList();
      if (!mounted || _selectedDistrictId != districtId) return;
      final LocationItem? selectedSubcounty = data
          .where((subcounty) => subcounty.name == selectedSubcountyName)
          .firstOrNull;
      setState(() {
        _subcounties = data;
        _isLoadingSubcounties = false;
        _selectedSubcountyId = selectedSubcounty?.id;
        _selectedSubcountyName =
            selectedSubcounty?.name ?? selectedSubcountyName ?? '';
      });
      if (selectedSubcounty != null) {
        await _loadWards(
          selectedSubcounty.id,
          selectedWardName: selectedWardName,
        );
      }
    } catch (error) {
      if (!mounted || _selectedDistrictId != districtId) return;
      setState(() => _isLoadingSubcounties = false);
      _showLocationLoadError('subcounties', error);
    }
  }

  Future<void> _loadWards(
    String subcountyId, {
    String? selectedWardName,
  }) async {
    setState(() {
      _isLoadingWards = true;
      _wards = [];
      _selectedWardId = null;
    });

    try {
      final List<Map<String, dynamic>> rows = await Supabase.instance.client
          .from('wards')
          .select('id, name')
          .eq('subcounty_id', subcountyId)
          .order('name');
      final List<LocationItem> data = rows
          .map(
            (row) => LocationItem(
              id: row['id'].toString(),
              name: row['name'] as String,
            ),
          )
          .toList();
      if (!mounted || _selectedSubcountyId != subcountyId) return;
      final LocationItem? selectedWard = data
          .where((ward) => ward.name == selectedWardName)
          .firstOrNull;
      setState(() {
        _wards = data;
        _isLoadingWards = false;
        _selectedWardId = selectedWard?.id;
        _selectedWardName = selectedWard?.name ?? selectedWardName ?? '';
      });
    } catch (error) {
      if (!mounted || _selectedSubcountyId != subcountyId) return;
      setState(() => _isLoadingWards = false);
      _showLocationLoadError('wards', error);
    }
  }

  void _showLocationLoadError(String location, Object error) {
    debugPrint('Failed to load $location: $error');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not load $location. Please try again.')),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final int remaining =
        3 - _existingImageUrls.length - _selectedImages.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can upload at most 3 images.')),
      );
      return;
    }

    try {
      final List<XFile> images;
      if (source == ImageSource.gallery) {
        images = await _picker.pickMultiImage(
          imageQuality: 85,
          limit: remaining,
        );
      } else {
        final XFile? image = await _picker.pickImage(
          source: source,
          imageQuality: 85,
        );
        images = image == null ? <XFile>[] : <XFile>[image];
      }
      if (images.isEmpty) return;
      final List<XFile> selected = images.take(remaining).toList();
      final List<Uint8List> bytes = await Future.wait(
        selected.map((XFile image) => image.readAsBytes()),
      );
      if (!mounted) return;
      setState(() {
        _selectedImages.addAll(selected);
        _selectedImageBytes.addAll(bytes);
      });
    } catch (error) {
      debugPrint('Could not pick listing images: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not pick images. Please try again.'),
        ),
      );
    }
  }

  String _fileExtension(String name) {
    final int dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return 'jpg';
    final String ext = name.substring(dot + 1).toLowerCase();
    return ext.replaceAll(RegExp(r'[^a-z0-9]'), '').isEmpty ? 'jpg' : ext;
  }

  Future<List<String>> _uploadImages(String userId) async {
    final SupabaseClient client = Supabase.instance.client;
    final int uploadBatchId = DateTime.now().microsecondsSinceEpoch;
    return Future.wait<String>(
      List<Future<String>>.generate(_selectedImages.length, (int index) async {
        final XFile image = _selectedImages[index];
        final String ext = _fileExtension(image.name);
        final String path = 'products/$userId/${uploadBatchId}_$index.$ext';
        final String contentType =
            image.mimeType ??
            (ext == 'png'
                ? 'image/png'
                : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg');
        await client.storage
            .from('product_images')
            .uploadBinary(
              path,
              _selectedImageBytes[index],
              fileOptions: FileOptions(upsert: true, contentType: contentType),
            );
        return client.storage.from('product_images').getPublicUrl(path);
      }),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final AuthProvider auth = context.read<AuthProvider>();
    if (!auth.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please sign in to publish a listing.'),
          action: SnackBarAction(
            label: 'Sign In',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SignInScreen())),
          ),
        ),
      );
      return;
    }

    final user = auth.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again to publish.')),
      );
      return;
    }
    final String phone = user.phone.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A phone number is required to publish a listing.'),
        ),
      );
      return;
    }

    if (!_acceptGuidelines) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please confirm your listing follows marketplace guidelines.',
          ),
        ),
      );
      return;
    }

    if (_existingImageUrls.length + _selectedImages.length == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one listing image.')),
      );
      return;
    }

    if (_selectedDistrictName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a District.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final SupabaseClient client = Supabase.instance.client;
      final MarketProvider marketProvider = context.read<MarketProvider>();
      final List<String> imageUrls = <String>[
        ..._existingImageUrls,
        ...await _uploadImages(user.id),
      ];

      final String description = _descriptionController.text.trim();

      final Map<String, dynamic> listing = <String, dynamic>{
        'name': _nameController.text.trim(),
        'description': description.isEmpty ? null : description,
        'price_per_kg': double.tryParse(_priceController.text.trim()) ?? 0,
        'price_source': _selectedPriceSource,
        'quantity_kg': double.tryParse(_quantityController.text.trim()) ?? 0,
        'unit': _selectedUnit,
        'category': _selectedCategory,
        'image_url': imageUrls.first,
        'image_urls': imageUrls,
        'district': _selectedDistrictName.isEmpty
            ? 'Unknown'
            : _selectedDistrictName,
        'subcounty': _selectedSubcountyName.isEmpty
            ? 'Unknown'
            : _selectedSubcountyName,
        'ward': _selectedWardName.isEmpty ? 'Unknown' : _selectedWardName,
        'farmer_phone': phone,
        'show_seller_number': _showPhoneNumber,
      };

      final ProductModel? editingProduct = widget.product;
      if (editingProduct == null) {
        listing.addAll(<String, dynamic>{
          'status': 'available',
          'source': 'user',
          'farmer_id': user.id,
          'created_at': DateTime.now().toIso8601String(),
        });
        await client.from('products').insert(listing);
      } else {
        if (editingProduct.farmerId.isNotEmpty) {
          await client
              .from('products')
              .update(listing)
              .eq('id', editingProduct.id)
              .eq('farmer_id', user.id)
              .select('id')
              .maybeSingle();
        } else {
          await client
              .from('products')
              .update(listing)
              .eq('id', editingProduct.id)
              .eq('farmer_phone', phone)
              .select('id')
              .maybeSingle();
        }
      }

      unawaited(marketProvider.fetchProducts());
      if (!mounted) return;

      if (_isEditing) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing updated successfully.')),
        );
        Navigator.of(context).pop(true);
        return;
      }

      _nameController.clear();
      _descriptionController.clear();
      _priceController.clear();
      _quantityController.clear();
      setState(() {
        _selectedImages.clear();
        _selectedImageBytes.clear();
        _existingImageUrls.clear();
        _selectedCategory = 'Crops';
        _selectedPriceSource = 'Farmgate';
        _selectedUnit = 'KG';
        _showPhoneNumber = false;
        _acceptGuidelines = false;
        _selectedDistrictId = null;
        _selectedSubcountyId = null;
        _selectedWardId = null;
        _selectedDistrictName = '';
        _selectedSubcountyName = '';
        _selectedWardName = '';
        _subcounties = [];
        _wards = [];
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product Listed Successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'We could not publish your listing. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool signedIn = context.watch<AuthProvider>().isSignedIn;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: ScrollEdgeButtons.builder(
        bottomOffset: 20,
        builder: (ScrollController controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing
                      ? 'Update your marketplace listing.'
                      : 'Create a new listing for the marketplace.',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 12),
                if (!signedIn) ...[
                  _buildLightCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sign in required',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sign in to publish listings. Your session will be used to attach the listing to your account.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SignInScreen(),
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryGreen,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.login),
                          label: const Text('Sign In'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildLightCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildImagePicker(),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _nameController,
                          label: 'Listing title',
                          hint: _selectedCategory == 'Jobs'
                              ? 'e.g. Farm worker'
                              : 'e.g. Fresh Maize',
                          icon: Icons.inventory_2_outlined,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter a listing title';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _descriptionController,
                          label: 'Description (optional)',
                          hint: 'Describe what you are offering',
                          icon: Icons.notes_outlined,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),
                        _buildDropdown<String>(
                          label: 'Category',
                          value: _selectedCategory,
                          items: _categories,
                          icon: Icons.category_outlined,
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _selectedCategory = value;
                              final List<String> availableUnits =
                                  _unitsForCategory(value);
                              if (!availableUnits.contains(_selectedUnit)) {
                                _selectedUnit = _defaultUnitForCategory(value);
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_selectedCategory != 'Jobs' &&
                            _selectedCategory != 'Services') ...[
                          _buildDropdown<String>(
                            label: 'Price type',
                            value: _selectedPriceSource,
                            items: ProductModel.priceSources,
                            icon: Icons.price_change_outlined,
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _selectedPriceSource = value);
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: _priceController,
                                label: _selectedCategory == 'Jobs'
                                    ? 'Pay (UGX)'
                                    : _selectedCategory == 'Services'
                                    ? 'Service price (UGX)'
                                    : 'Price (UGX)',
                                hint: 'e.g. 1500',
                                icon: Icons.payments_outlined,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter price';
                                  }
                                  if (double.tryParse(value.trim()) == null) {
                                    return 'Invalid';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: _quantityController,
                                label: _selectedCategory == 'Jobs'
                                    ? 'Openings'
                                    : 'Quantity',
                                hint: _selectedCategory == 'Jobs'
                                    ? 'e.g. 1'
                                    : 'e.g. 20',
                                icon: Icons.scale_outlined,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter quantity';
                                  }
                                  if (double.tryParse(value.trim()) == null) {
                                    return 'Invalid';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildDropdown<String>(
                          label: 'Unit',
                          value: _selectedUnit,
                          items: _unitsForCategory(_selectedCategory),
                          icon: Icons.straighten_outlined,
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _selectedUnit = value);
                          },
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Location Details',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 8),
                        // ── CASCADING DROPDOWNS ──
                        _buildLocationDropdown(
                          label: 'District',
                          value: _selectedDistrictId,
                          items: _districts,
                          isLoading: _isLoadingDistricts,
                          onChanged: (val) {
                            if (val == null) return;
                            final district = _districts.firstWhere(
                              (d) => d.id == val,
                            );
                            setState(() {
                              _selectedDistrictId = val;
                              _selectedDistrictName = district.name;
                              _selectedSubcountyId = null;
                              _selectedSubcountyName = '';
                              _selectedWardId = null;
                              _selectedWardName = '';
                            });
                            _loadSubcounties(val);
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildLocationDropdown(
                          label: 'Subcounty',
                          value: _selectedSubcountyId,
                          items: _subcounties,
                          isLoading: _isLoadingSubcounties,
                          isDisabled: _selectedDistrictId == null,
                          onChanged: (val) {
                            if (val == null) return;
                            final subcounty = _subcounties.firstWhere(
                              (s) => s.id == val,
                            );
                            setState(() {
                              _selectedSubcountyId = val;
                              _selectedSubcountyName = subcounty.name;
                              _selectedWardId = null;
                              _selectedWardName = '';
                            });
                            _loadWards(val);
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildLocationDropdown(
                          label: 'Ward',
                          value: _selectedWardId,
                          items: _wards,
                          isLoading: _isLoadingWards,
                          isDisabled:
                              _selectedSubcountyId == null || _wards.isEmpty,
                          onChanged: (val) {
                            if (val == null) return;
                            final ward = _wards.firstWhere((w) => w.id == val);
                            setState(() {
                              _selectedWardId = val;
                              _selectedWardName = ward.name;
                            });
                          },
                        ),

                        const SizedBox(height: 20),
                        // ── SWITCH ──
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: SwitchListTile.adaptive(
                            value: _showPhoneNumber,
                            onChanged: (bool v) =>
                                setState(() => _showPhoneNumber = v),
                            activeThumbColor: AppColors.primaryGreen,
                            title: Text(
                              'Show my phone number to buyers',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              'If off, buyers can enquire in-app without seeing your number.',
                              style: GoogleFonts.inter(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        // ── CHECKBOX ──
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: CheckboxListTile(
                            value: _acceptGuidelines,
                            onChanged: (bool? v) =>
                                setState(() => _acceptGuidelines = v ?? false),
                            activeColor: AppColors.primaryGreen,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            dense: true,
                            title: Text(
                              'I confirm this listing is accurate, lawful, and follows guidelines.',
                              style: GoogleFonts.inter(
                                color: Colors.black87,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'No prohibited, misleading, or unsafe items/services.',
                                style: GoogleFonts.inter(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isSubmitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: _isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.upload_outlined),
                            label: Text(
                              _isSubmitting
                                  ? 'Publishing...'
                                  : (signedIn
                                        ? (_isEditing
                                              ? 'Save Changes'
                                              : 'Publish Listing')
                                        : 'Sign In to Publish'),
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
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
      ),
    );
  }

  Widget _buildLightCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildImagePicker() {
    return Container(
      height: 222,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.grey.shade300,
          style: BorderStyle.solid,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Expanded(child: _buildImagePickerContent()),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${_existingImageUrls.length + _selectedImages.length}/3 images • At least 1 required',
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[700]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePickerContent() {
    final int imageCount = _existingImageUrls.length + _selectedImages.length;
    return ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (int index = 0; index < _existingImageUrls.length; index++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _buildImageThumbnail(
              Image.network(
                _existingImageUrls[index],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined, color: Colors.grey),
                ),
              ),
              onRemove: () =>
                  setState(() => _existingImageUrls.removeAt(index)),
            ),
          ),
        for (int index = 0; index < _selectedImages.length; index++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _buildImageThumbnail(
              Image.memory(_selectedImageBytes[index], fit: BoxFit.cover),
              onRemove: () => setState(() {
                _selectedImages.removeAt(index);
                _selectedImageBytes.removeAt(index);
              }),
            ),
          ),
        if (imageCount < 3)
          _buildAddImageTile(width: imageCount == 0 ? 280 : 148),
      ],
    );
  }

  Widget _buildImageThumbnail(Widget image, {required VoidCallback onRemove}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 140,
        height: 176,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                onPressed: onRemove,
                tooltip: 'Remove image',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(32, 32),
                  padding: const EdgeInsets.all(4),
                ),
                icon: const Icon(Icons.close, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddImageTile({required double width}) {
    return Container(
      width: width,
      height: 176,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_photo_alternate_outlined, color: Colors.grey),
          const SizedBox(height: 4),
          Text(
            'Add image',
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          _buildImageSourceButton(
            icon: Icons.photo_library_outlined,
            label: 'Gallery',
            onTap: () => _pickImage(ImageSource.gallery),
          ),
          _buildImageSourceButton(
            icon: Icons.camera_alt_outlined,
            label: 'Camera',
            onTap: () => _pickImage(ImageSource.camera),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSourceButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryGreen,
        side: BorderSide(color: AppColors.primaryGreen.withValues(alpha: 0.5)),
        backgroundColor: AppColors.primaryGreen.withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.black87),
      decoration: _inputDecoration(label: label, hint: hint, icon: icon),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    final OutlineInputBorder border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.grey[600]),
      labelStyle: TextStyle(color: Colors.grey[600]),
      hintStyle: TextStyle(color: Colors.grey[400]),
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: AppColors.primaryGreen),
      ),
      errorBorder: border.copyWith(
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: border.copyWith(
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<T> items,
    required IconData icon,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    isExpanded: true,
                    menuMaxHeight: 280,
                    borderRadius: BorderRadius.circular(12),
                    dropdownColor: Colors.white,
                    iconEnabledColor: Colors.grey[600],
                    style: const TextStyle(color: Colors.black87),
                    items: items
                        .map(
                          (item) => DropdownMenuItem<T>(
                            value: item,
                            child: Text(item.toString()),
                          ),
                        )
                        .toList(),
                    onChanged: onChanged,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationDropdown({
    required String label,
    required String? value,
    required List<LocationItem> items,
    required bool isLoading,
    bool isDisabled = false,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isDisabled ? Colors.grey[100] : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            color: isDisabled ? Colors.grey[400] : Colors.grey[600],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: value,
                      isExpanded: true,
                      hint: Text(
                        'Select $label',
                        style: TextStyle(color: Colors.grey[400]),
                      ),
                      menuMaxHeight: 280,
                      borderRadius: BorderRadius.circular(12),
                      dropdownColor: Colors.white,
                      iconEnabledColor: isDisabled
                          ? Colors.transparent
                          : Colors.grey[600],
                      style: TextStyle(
                        color: isDisabled ? Colors.grey[400] : Colors.black87,
                      ),
                      items: items
                          .map(
                            (item) => DropdownMenuItem<String>(
                              value: item.id,
                              child: Text(item.name),
                            ),
                          )
                          .toList(),
                      onChanged: isDisabled ? null : onChanged,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
