import 'dart:ui' show PathMetric;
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
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../auth/sign_in_screen.dart';

// ── Mock Data Models for Locations ──
// Replace these with your actual database models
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
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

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

  static const List<String> _categories = <String>[
    'Crops', 'Livestock', 'Services', 'Tools', 'Jobs', 'Other',
  ];

  static const List<String> _units = <String>[
    'KG', 'Bag', 'Piece', 'Litre', 'Acre', 'Service',
  ];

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
    
    _selectedPriceSource = ProductModel.priceSources.contains(product.priceSource) ? product.priceSource : 'Farmgate';
    _selectedCategory = _categories.contains(product.category) ? product.category : 'Other';
    _selectedUnit = _units.contains(product.unit) ? product.unit : 'KG';
    _showPhoneNumber = product.showSellerNumber;
    _acceptGuidelines = true;
  }

  Future<void> _loadInitialLocations() async {
    // 1. Fetch Districts
    final districts = await _fetchDistricts();
    if (!mounted) return;
    setState(() {
      _districts = districts;
      _isLoadingDistricts = false;
      // Try to match the product's district if editing
      if (_selectedDistrictName.isNotEmpty) {
        final match = _districts.where((d) => d.name == _selectedDistrictName).firstOrNull;
        if (match != null) {
          _selectedDistrictId = match.id;
          _loadSubcounties(match.id); // Cascade down
        }
      }
    });
  }

  Future<List<LocationItem>> _fetchDistricts() async {
    // TODO: Replace with actual Supabase query
    // Example: final data = await Supabase.instance.client.from('districts').select('id, name');
    await Future.delayed(const Duration(milliseconds: 500)); // Simulate network
    return [
      LocationItem(id: 'd1', name: 'Lira'),
      LocationItem(id: 'd2', name: 'Apac'),
      LocationItem(id: 'd3', name: 'Dokolo'),
    ];
  }

  Future<void> _loadSubcounties(String districtId) async {
    setState(() {
      _isLoadingSubcounties = true;
      _subcounties = [];
      _wards = [];
      _selectedSubcountyId = null;
      _selectedSubcountyName = '';
      _selectedWardId = null;
      _selectedWardName = '';
    });

    // TODO: Replace with actual Supabase query
    // Example: final data = await Supabase.instance.client.from('subcounties').select('id, name').eq('district_id', districtId);
    await Future.delayed(const Duration(milliseconds: 400)); 
    final data = districtId == 'd1' 
      ? [LocationItem(id: 's1', name: 'Lira City East'), LocationItem(id: 's2', name: 'Adyel')] 
      : [LocationItem(id: 's3', name: 'Apac Central')];

    if (!mounted) return;
    setState(() {
      _subcounties = data;
      _isLoadingSubcounties = false;
      
      // Try to match product's subcounty if editing
      if (_selectedSubcountyName.isNotEmpty) {
        final match = _subcounties.where((s) => s.name == _selectedSubcountyName).firstOrNull;
        if (match != null) {
          _selectedSubcountyId = match.id;
          _loadWards(match.id);
        }
      }
    });
  }

  Future<void> _loadWards(String subcountyId) async {
    setState(() {
      _isLoadingWards = true;
      _wards = [];
      _selectedWardId = null;
      _selectedWardName = '';
    });

    // TODO: Replace with actual Supabase query
    // Example: final data = await Supabase.instance.client.from('wards').select('id, name').eq('subcounty_id', subcountyId);
    await Future.delayed(const Duration(milliseconds: 400)); 
    final data = subcountyId == 's1' 
      ? [LocationItem(id: 'w1', name: 'Adyel Ward'), LocationItem(id: 'w2', name: 'Central Ward')] 
      : [LocationItem(id: 'w3', name: 'General Ward')];

    if (!mounted) return;
    setState(() {
      _wards = data;
      _isLoadingWards = false;
      
      // Try to match product's ward if editing
      if (_selectedWardName.isNotEmpty) {
        final match = _wards.where((w) => w.name == _selectedWardName).firstOrNull;
        if (match != null) {
          _selectedWardId = match.id;
        }
      }
    });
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
    try {
      final XFile? image = await _picker.pickImage(source: source, imageQuality: 85);
      if (image == null) return;
      final Uint8List bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImage = image;
        _selectedImageBytes = bytes;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not pick image.')),
      );
    }
  }

  String _fileExtension(String name) {
    final int dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return 'jpg';
    final String ext = name.substring(dot + 1).toLowerCase();
    return ext.replaceAll(RegExp(r'[^a-z0-9]'), '').isEmpty ? 'jpg' : ext;
  }

  Future<String?> _uploadImage(String userId) async {
    if (_selectedImage == null || _selectedImageBytes == null) return null;

    final SupabaseClient client = Supabase.instance.client;
    final String ext = _fileExtension(_selectedImage!.name);
    final String path = 'products/$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final String contentType = _selectedImage!.mimeType ?? (ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg');

    const List<String> buckets = <String>['product-images', 'products', 'marketplace-images', 'images', 'public'];

    Object? lastError;
    for (final String bucket in buckets) {
      try {
        await client.storage.from(bucket).uploadBinary(
          path, _selectedImageBytes!,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
        return client.storage.from(bucket).getPublicUrl(path);
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Image upload failed. ($lastError)');
  }

  Future<void> _submit() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final AuthProvider auth = context.read<AuthProvider>();
    if (!auth.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please sign in to publish a listing.'),
          action: SnackBarAction(
            label: 'Sign In',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen())),
          ),
        ),
      );
      return;
    }

    if (!_acceptGuidelines) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please confirm your listing follows marketplace guidelines.')),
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
      final user = auth.user!;
      String? imageUrl = widget.product?.imageUrl;
      if (_selectedImageBytes != null) {
        try {
          imageUrl = await _uploadImage(user.id);
        } catch (e) {
          debugPrint('Image upload failed; publishing without image: $e');
          imageUrl = null;
        }
      }

      final String description = _descriptionController.text.trim();
      final String phone = user.phone;

      // DB insertion uses the NAMES, not IDs, as requested
      final Map<String, dynamic> listing = <String, dynamic>{
        'name': _nameController.text.trim(),
        'description': description.isEmpty ? null : description,
        'price_per_kg': double.tryParse(_priceController.text.trim()) ?? 0,
        'price_source': _selectedPriceSource,
        'quantity_kg': double.tryParse(_quantityController.text.trim()) ?? 0,
        'unit': _selectedUnit,
        'category': _selectedCategory,
        'image_url': imageUrl,
        'district': _selectedDistrictName.isEmpty ? 'Unknown' : _selectedDistrictName,
        'subcounty': _selectedSubcountyName.isEmpty ? 'Unknown' : _selectedSubcountyName,
        'ward': _selectedWardName.isEmpty ? 'Unknown' : _selectedWardName,
        'farmer_phone': phone.trim().isEmpty ? null : phone.trim(),
        'show_seller_number': _showPhoneNumber && phone.trim().isNotEmpty,
      };
      
      final ProductModel? editingProduct = widget.product;
      if (editingProduct == null) {
        listing.addAll(<String, dynamic>{
          'status': 'available',
          'source': 'user',
          'user_id': user.id,
          'created_at': DateTime.now().toIso8601String(),
        });
        await client.from('products').insert(listing);
      } else {
        final Map<String, dynamic>? updated;
        if (editingProduct.userId.isNotEmpty) {
          updated = await client.from('products').update(listing).eq('id', editingProduct.id).eq('user_id', user.id).select('id').maybeSingle();
        } else {
          updated = await client.from('products').update(listing).eq('id', editingProduct.id).eq('farmer_phone', phone).select('id').maybeSingle();
        }
        if (updated == null) {
          throw StateError('This listing could not be updated. It may have been removed or is no longer yours.');
        }
      }

      if (!mounted) return;
      await context.read<MarketProvider>().fetchProducts();
      if (!mounted) return;

      if (_isEditing) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing updated successfully.')));
        Navigator.of(context).pop(true);
        return;
      }

      // Reset form
      _nameController.clear();
      _descriptionController.clear();
      _priceController.clear();
      _quantityController.clear();
      setState(() {
        _selectedImage = null;
        _selectedImageBytes = null;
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

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product Listed Successfully')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to publish listing: $e')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool signedIn = context.watch<AuthProvider>().isSignedIn;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Light background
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
                  _isEditing ? 'Update your marketplace listing.' : 'Create a new listing for the marketplace.',
                  style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[700]),
                ),
                const SizedBox(height: 12),
                if (!signedIn) ...[
                  _buildLightCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sign in required',
                          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black87),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sign in to publish listings. Your session will be used to attach the listing to your account.',
                          style: GoogleFonts.inter(fontSize: 13, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen())),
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
                          label: 'Product name',
                          hint: 'e.g. Fresh Maize',
                          icon: Icons.inventory_2_outlined,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) return 'Enter a product name';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _descriptionController,
                          label: 'Description (optional)',
                          hint: 'Describe your product or service',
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
                            setState(() => _selectedCategory = value);
                          },
                        ),
                        const SizedBox(height: 12),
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
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: _priceController,
                                label: 'Price (UGX)',
                                hint: 'e.g. 1500',
                                icon: Icons.payments_outlined,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) return 'Enter price';
                                  if (double.tryParse(value.trim()) == null) return 'Invalid';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: _quantityController,
                                label: 'Quantity',
                                hint: 'e.g. 20',
                                icon: Icons.scale_outlined,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) return 'Enter quantity';
                                  if (double.tryParse(value.trim()) == null) return 'Invalid';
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
                          items: _units,
                          icon: Icons.straighten_outlined,
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _selectedUnit = value);
                          },
                        ),
                        const SizedBox(height: 20),
                        Text('Location Details', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.black87)),
                        const SizedBox(height: 8),
                        // ── CASCADING DROPDOWNS ──
                        _buildLocationDropdown(
                          label: 'District',
                          value: _selectedDistrictId,
                          items: _districts,
                          isLoading: _isLoadingDistricts,
                          onChanged: (val) {
                            if (val == null) return;
                            final district = _districts.firstWhere((d) => d.id == val);
                            setState(() {
                              _selectedDistrictId = val;
                              _selectedDistrictName = district.name;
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
                            final subcounty = _subcounties.firstWhere((s) => s.id == val);
                            setState(() {
                              _selectedSubcountyId = val;
                              _selectedSubcountyName = subcounty.name;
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
                          isDisabled: _selectedSubcountyId == null,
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
                            onChanged: (bool v) => setState(() => _showPhoneNumber = v),
                            activeThumbColor: AppColors.primaryGreen,
                            title: Text(
                              'Show my phone number to buyers',
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.black87, fontSize: 14),
                            ),
                            subtitle: Text(
                              'If off, buyers can enquire in-app without seeing your number.',
                              style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 12),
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
                            onChanged: (bool? v) => setState(() => _acceptGuidelines = v ?? false),
                            activeColor: AppColors.primaryGreen,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            dense: true,
                            title: Text(
                              'I confirm this listing is accurate, lawful, and follows guidelines.',
                              style: GoogleFonts.inter(color: Colors.black87, fontSize: 13, height: 1.35),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'No prohibited, misleading, or unsafe items/services.',
                                style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 12),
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
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            icon: _isSubmitting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.upload_outlined),
                            label: Text(
                              _isSubmitting ? 'Publishing...' : (signedIn ? (_isEditing ? 'Save Changes' : 'Publish Listing') : 'Sign In to Publish'),
                              style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16),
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
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
      ),
      child: _buildImagePickerContent(),
    );
  }

  Widget _buildImagePickerContent() {
    final Uint8List? bytes = _selectedImageBytes;
    final String? existingImageUrl = widget.product?.imageUrl;
    
    if (bytes == null && (existingImageUrl == null || existingImageUrl.trim().isEmpty)) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_photo_alternate_outlined, color: Colors.grey, size: 40),
          const SizedBox(height: 10),
          Text('Upload Image', style: GoogleFonts.poppins(color: Colors.black87, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildImageSourceButton(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                onTap: () => _pickImage(ImageSource.gallery),
              ),
              const SizedBox(width: 16),
              _buildImageSourceButton(
                icon: Icons.camera_alt_outlined,
                label: 'Camera',
                onTap: () => _pickImage(ImageSource.camera),
              ),
            ],
          ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (bytes != null)
            Image.memory(bytes, fit: BoxFit.cover)
          else
            Image.network(
              existingImageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.grey, size: 40)),
            ),
          Positioned(
            right: 10,
            top: 10,
            child: Row(
              children: [
                _buildOverlayButton(
                  label: 'Gallery',
                  onTap: () => _pickImage(ImageSource.gallery),
                ),
                const SizedBox(width: 8),
                _buildOverlayButton(
                  label: 'Camera',
                  onTap: () => _pickImage(ImageSource.camera),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayButton({required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label, style: GoogleFonts.inter(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildImageSourceButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryGreen,
        side: BorderSide(color: AppColors.primaryGreen.withValues(alpha: 0.5)),
        backgroundColor: AppColors.primaryGreen.withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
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

  InputDecoration _inputDecoration({required String label, required String hint, required IconData icon}) {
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
      focusedBorder: border.copyWith(borderSide: BorderSide(color: AppColors.primaryGreen)),
      errorBorder: border.copyWith(borderSide: const BorderSide(color: Colors.redAccent)),
      focusedErrorBorder: border.copyWith(borderSide: const BorderSide(color: Colors.redAccent)),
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
                Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    isExpanded: true,
                    menuMaxHeight: 280,
                    borderRadius: BorderRadius.circular(12),
                    dropdownColor: Colors.white,
                    iconEnabledColor: Colors.grey[600],
                    style: const TextStyle(color: Colors.black87),
                    items: items.map((item) => DropdownMenuItem<T>(value: item, child: Text(item.toString()))).toList(),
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
          Icon(Icons.location_on_outlined, color: isDisabled ? Colors.grey[400] : Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: value,
                      isExpanded: true,
                      hint: Text('Select $label', style: TextStyle(color: Colors.grey[400])),
                      menuMaxHeight: 280,
                      borderRadius: BorderRadius.circular(12),
                      dropdownColor: Colors.white,
                      iconEnabledColor: isDisabled ? Colors.transparent : Colors.grey[600],
                      style: TextStyle(color: isDisabled ? Colors.grey[400] : Colors.black87),
                      items: items.map((item) => DropdownMenuItem<String>(value: item.id, child: Text(item.name))).toList(),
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