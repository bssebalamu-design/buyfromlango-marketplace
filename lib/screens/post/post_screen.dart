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
  final TextEditingController _districtController = TextEditingController(
    text: 'Lira',
  );
  final TextEditingController _subcountyController = TextEditingController();
  final TextEditingController _wardController = TextEditingController();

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

  static const List<String> _categories = <String>[
    'Crops',
    'Livestock',
    'Services',
    'Tools',
    'Jobs',
    'Other',
  ];

  static const List<String> _units = <String>[
    'KG',
    'Bag',
    'Piece',
    'Litre',
    'Acre',
    'Service',
  ];

  @override
  void initState() {
    super.initState();
    final ProductModel? product = widget.product;
    _isEditing = product != null;
    if (product == null) return;

    _nameController.text = product.name;
    _descriptionController.text = product.description;
    _priceController.text = product.pricePerKg.toString();
    _quantityController.text = product.quantity;
    _districtController.text = product.district;
    _subcountyController.text = product.subcounty;
    _wardController.text = product.ward;
    _selectedPriceSource =
        ProductModel.priceSources.contains(product.priceSource)
        ? product.priceSource
        : 'Farmgate';
    _selectedCategory = _categories.contains(product.category)
        ? product.category
        : 'Other';
    _selectedUnit = _units.contains(product.unit) ? product.unit : 'KG';
    _showPhoneNumber = product.showSellerNumber;
    _acceptGuidelines = true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _districtController.dispose();
    _subcountyController.dispose();
    _wardController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (image == null) return;
      final Uint8List bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImage = image;
        _selectedImageBytes = bytes;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not pick image.')));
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
    final String path =
        'products/$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final String contentType =
        _selectedImage!.mimeType ??
        (ext == 'png'
            ? 'image/png'
            : ext == 'webp'
            ? 'image/webp'
            : 'image/jpeg');

    const List<String> buckets = <String>[
      'product-images',
      'products',
      'marketplace-images',
      'images',
      'public',
    ];

    Object? lastError;
    for (final String bucket in buckets) {
      try {
        await client.storage
            .from(bucket)
            .uploadBinary(
              path,
              _selectedImageBytes!,
              fileOptions: FileOptions(upsert: true, contentType: contentType),
            );
        return client.storage.from(bucket).getPublicUrl(path);
      } catch (e) {
        lastError = e;
      }
    }

    throw Exception(
      'Image upload failed. Check storage bucket/policies. ($lastError)',
    );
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
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SignInScreen()));
            },
          ),
        ),
      );
      return;
    }

    if (!_acceptGuidelines) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please confirm your listing follows marketplace guidelines before publishing.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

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

      final String district = _districtController.text.trim();
      final String subcounty = _subcountyController.text.trim();
      final String ward = _wardController.text.trim();
      final String description = _descriptionController.text.trim();
      final String phone = user.phone;

      final Map<String, dynamic> listing = <String, dynamic>{
        'name': _nameController.text.trim(),
        'description': description.isEmpty ? null : description,
        'price_per_kg': double.tryParse(_priceController.text.trim()) ?? 0,
        'price_source': _selectedPriceSource,
        'quantity_kg': double.tryParse(_quantityController.text.trim()) ?? 0,
        'unit': _selectedUnit,
        'category': _selectedCategory,
        'image_url': imageUrl,
        'district': district.isEmpty ? 'Unknown' : district,
        'subcounty': subcounty.isEmpty ? 'Unknown' : subcounty,
        'ward': ward.isEmpty ? 'Unknown' : ward,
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
          updated = await client
              .from('products')
              .update(listing)
              .eq('id', editingProduct.id)
              .eq('user_id', user.id)
              .select('id')
              .maybeSingle();
        } else {
          updated = await client
              .from('products')
              .update(listing)
              .eq('id', editingProduct.id)
              .eq('farmer_phone', phone)
              .select('id')
              .maybeSingle();
        }
        if (updated == null) {
          throw StateError(
            'This listing could not be updated. It may have been removed or is no longer yours.',
          );
        }
      }

      if (!mounted) return;
      await context.read<MarketProvider>().fetchProducts();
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
      _districtController.text = 'Lira';
      _subcountyController.clear();
      _wardController.clear();
      setState(() {
        _selectedImage = null;
        _selectedImageBytes = null;
        _selectedCategory = 'Crops';
        _selectedPriceSource = 'Farmgate';
        _selectedUnit = 'KG';
        _showPhoneNumber = false;
        _acceptGuidelines = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product Listed Successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to publish listing: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool signedIn = context.watch<AuthProvider>().isSignedIn;

    return Scaffold(
      backgroundColor: const Color(0xFF08140D),
      body: ScrollEdgeButtons.builder(
        bottomOffset: 20,
        builder: (ScrollController controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFF08140D),
                    Color(0xFF102418),
                    Color(0xFF183422),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isEditing
                        ? 'Update your marketplace listing.'
                        : 'Create a premium listing for the marketplace.',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!signedIn) ...[
                    GlassContainer(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(16),
                      color: const Color(0xCC0F172A),
                      borderColor: Colors.white24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sign in required',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sign in to publish listings. Your session will be used to attach the listing to your account.',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SignInScreen(),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.darkGreen,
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
                  GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    color: const Color(0xCC0F172A),
                    borderColor: Colors.white24,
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
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter a product name';
                              }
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
                              setState(() {
                                _selectedCategory = value;
                              });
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
                              setState(() {
                                _selectedPriceSource = value;
                              });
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
                                  label: 'Quantity',
                                  hint: 'e.g. 20',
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
                            items: _units,
                            icon: Icons.straighten_outlined,
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _selectedUnit = value;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _districtController,
                            label: 'District',
                            hint: 'e.g. Lira',
                            icon: Icons.map_outlined,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter district';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _subcountyController,
                            label: 'Subcounty',
                            hint: 'e.g. Lira City East',
                            icon: Icons.location_city_outlined,
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _wardController,
                            label: 'Ward',
                            hint: 'e.g. Adyel',
                            icon: Icons.location_on_outlined,
                          ),
                          const SizedBox(height: 14),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: SwitchListTile.adaptive(
                              value: _showPhoneNumber,
                              onChanged: (bool v) =>
                                  setState(() => _showPhoneNumber = v),
                              activeThumbColor: AppColors.primaryGreen,
                              activeTrackColor: AppColors.primaryGreen
                                  .withValues(alpha: 0.35),
                              title: Text(
                                'Show my phone number to buyers',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                'If off, buyers can enquire in-app without seeing your number on the listing.',
                                style: GoogleFonts.inter(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: CheckboxListTile(
                              value: _acceptGuidelines,
                              onChanged: (bool? v) => setState(
                                () => _acceptGuidelines = v ?? false,
                              ),
                              activeColor: AppColors.primaryGreen,
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              dense: true,
                              title: Text(
                                'I confirm this listing is accurate, lawful, and follows marketplace/community guidelines.',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'No prohibited, misleading, or unsafe items/services. You are responsible for your listing and communications.',
                                  style: GoogleFonts.inter(
                                    color: Colors.white70,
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
                                backgroundColor: AppColors.darkGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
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
      ),
    );
  }

  Widget _buildImagePicker() {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _pickImage,
      child: CustomPaint(
        foregroundPainter: const _DashedBorderPainter(),
        child: Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
          ),
          child: _buildImagePickerContent(),
        ),
      ),
    );
  }

  Widget _buildImagePickerContent() {
    final Uint8List? bytes = _selectedImageBytes;
    final String? existingImageUrl = widget.product?.imageUrl;
    if (bytes == null &&
        (existingImageUrl == null || existingImageUrl.trim().isEmpty)) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_photo_alternate_outlined,
            color: Colors.white70,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            'Upload Image',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap to choose from gallery',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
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
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white70,
                  size: 40,
                ),
              ),
            ),
          Positioned(
            right: 10,
            top: 10,
            child: GlassContainer(
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                'Change image',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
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
      style: const TextStyle(color: Colors.white),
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
      borderSide: const BorderSide(color: Colors.white24),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.white70),
      labelStyle: const TextStyle(color: Colors.white54),
      hintStyle: const TextStyle(color: Colors.white54),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      border: border,
      enabledBorder: border,
      focusedBorder: border,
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
    return GlassContainer(
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: Colors.white.withValues(alpha: 0.05),
      borderColor: Colors.white24,
      child: Row(
        children: [
          Icon(icon, color: Colors.white70),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    isExpanded: true,
                    menuMaxHeight: 280,
                    borderRadius: BorderRadius.circular(12),
                    dropdownColor: const Color(0xFF1E293B),
                    iconEnabledColor: Colors.white70,
                    style: const TextStyle(color: Colors.white),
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
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final RRect border = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    ).deflate(1);
    final Path path = Path()..addRRect(border);
    final Paint paint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = (distance + 7).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) => false;
}
