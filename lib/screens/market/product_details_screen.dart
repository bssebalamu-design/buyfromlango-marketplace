import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moinsen_screen_recording/moinsen_screen_recording.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';

import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/market_provider.dart';
import '../../services/marketplace_request_repository.dart';
import '../../services/remote_chat_repository.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/product_card.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../../widgets/sms_fallback_button.dart';
import '../auth/sign_in_screen.dart';
import '../chats/chat_detail_screen.dart';
import '../post/post_screen.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.product});

  final ProductModel product;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final ScreenshotController _screenshotController = ScreenshotController();
  final ScrollController _scrollController = ScrollController();
  final PageController _imagePageController = PageController();
  bool _isRecordingVideo = false;
  int _currentImageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<MarketProvider>().markViewed(widget.product.id);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _imagePageController.dispose();
    super.dispose();
  }

  ProductModel get product => widget.product;

  @override
  Widget build(BuildContext context) {
    final MarketProvider market = context.watch<MarketProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final AppSettingsProvider settings = context.watch<AppSettingsProvider>();
    final ProductModel product = widget.product;
    final String quantityText = '${product.quantity} ${product.unit}'.trim();
    final String categoryType = product.category.trim().toLowerCase();
    final String sellerDisplay = product.sellerName.trim().isNotEmpty
        ? product.sellerName.trim()
        : (product.farmerPhone.trim().isNotEmpty
              ? 'Community seller'
              : 'Local seller');
    final double? avg = <String>{'jobs', 'services'}.contains(categoryType)
        ? null
        : market.categoryAveragePrice(product.category);
    final List<ProductModel> similar = market.similarProductsFor(
      product,
      limit: 6,
    );
    final bool saved = market.isSaved(product.id);
    final String posterType =
        product.source.trim().toLowerCase().contains('sms') ? 'SMS' : 'APP';
    final String? currentUserId = auth.user?.id;
    final String currentPhoneDigits =
        auth.user?.phone.replaceAll(RegExp(r'\D'), '') ?? '';
    final String listingPhoneDigits = product.farmerPhone.replaceAll(
      RegExp(r'\D'),
      '',
    );
    final bool isOwner =
        currentUserId != null &&
        (product.userId == currentUserId ||
            product.farmerId == currentUserId ||
            (currentPhoneDigits.isNotEmpty &&
                currentPhoneDigits == listingPhoneDigits));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Screenshot(
        controller: _screenshotController,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: AppColors.backgroundGradient,
          ),
          child: Stack(
            children: [
              // ── SCROLL BUTTONS wrap the scroll view ──
              ScrollEdgeButtons(
                controller: _scrollController,
                bottomOffset: 120, // clear the bottom Call/Chat bar
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          SizedBox(
                            height: 360,
                            width: double.infinity,
                            child: _buildHeaderImage(),
                          ),
                          Positioned(
                            top: MediaQuery.of(context).padding.top + 12,
                            left: 16,
                            right: 16,
                            child: Row(
                              children: [
                                GlassContainer(
                                  borderRadius: 14,
                                  padding: const EdgeInsets.all(8),
                                  onTap: () => Navigator.of(context).maybePop(),
                                  child: const Icon(
                                    Icons.arrow_back,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                if (isOwner) ...[
                                  GlassContainer(
                                    borderRadius: 14,
                                    padding: const EdgeInsets.all(8),
                                    onTap: () => _editListing(context),
                                    child: const Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GlassContainer(
                                    borderRadius: 14,
                                    padding: const EdgeInsets.all(8),
                                    onTap: () => _deleteListing(context),
                                    child: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.errorRed,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                GlassContainer(
                                  borderRadius: 14,
                                  padding: const EdgeInsets.all(8),
                                  onTap: () => market.toggleSaved(product.id),
                                  child: Icon(
                                    saved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    color: saved
                                        ? AppColors.primaryGreen
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // PHOTO / VIDEO SCREENSHOT BUTTON
                                GlassContainer(
                                  borderRadius: 14,
                                  padding: const EdgeInsets.all(8),
                                  onTap: _isRecordingVideo
                                      ? null
                                      : _showCaptureMenu,
                                  child: Icon(
                                    _isRecordingVideo
                                        ? Icons.stop_circle
                                        : Icons.camera_alt_outlined,
                                    color: _isRecordingVideo
                                        ? Colors.redAccent
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GlassContainer(
                                  borderRadius: 14,
                                  padding: const EdgeInsets.all(8),
                                  onTap: () => _shareListing(context),
                                  child: const Icon(
                                    Icons.share_outlined,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: GlassContainer(
                          borderRadius: 24,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _TagChip(
                                    label: product.category,
                                    icon: Icons.category_outlined,
                                  ),
                                  if (market.isNewToday(product))
                                    const _TagChip(
                                      label: 'Fresh today',
                                      icon: Icons.new_releases_outlined,
                                    ),
                                  if (market.isBudgetDeal(product))
                                    const _TagChip(
                                      label: 'Value pick',
                                      icon: Icons.savings_outlined,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                product.name,
                                style: GoogleFonts.poppins(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${categoryType == 'jobs'
                                    ? 'Pay'
                                    : categoryType == 'services'
                                    ? 'Service price'
                                    : '${product.priceSource} Price'}: '
                                '${product.pricePerKg.toStringAsFixed(0)} UGX per ${product.unit}',
                                style: GoogleFonts.poppins(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryGreen,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.access_time,
                                    size: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    timeago.format(product.createdAt),
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    posterType,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkGreen,
                                    ),
                                  ),
                                ],
                              ),
                              if (avg != null && avg > 0) ...[
                                const SizedBox(height: 10),
                                _buildPriceInsight(avg),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!isOwner &&
                        product.status.trim().toLowerCase() == 'available')
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: GlassContainer(
                            borderRadius: 20,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _makeOffer(context),
                                    icon: const Icon(
                                      Icons.local_offer_outlined,
                                    ),
                                    label: const Text('Make offer'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => _placeOrder(context),
                                    icon: Icon(
                                      product.category.toLowerCase() == 'jobs'
                                          ? Icons.work_outline
                                          : Icons.shopping_bag_outlined,
                                    ),
                                    label: Text(
                                      product.category.toLowerCase() == 'jobs'
                                          ? 'Apply'
                                          : 'Place order',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 160),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (product.description.trim().isNotEmpty) ...[
                              Text(
                                'About this listing',
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              GlassContainer(
                                borderRadius: 20,
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  product.description.trim(),
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    height: 1.45,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (settings.smsGatewayNumber != null &&
                                settings.smsProductDetailsCommand != null) ...[
                              SmsFallbackButton(
                                gatewayNumber: settings.smsGatewayNumber!,
                                command:
                                    '${settings.smsProductDetailsCommand} ${product.name}',
                              ),
                              const SizedBox(height: 16),
                            ],
                            Text(
                              'Details',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            GlassContainer(
                              borderRadius: 20,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  _DetailRow(
                                    icon: Icons.category_outlined,
                                    label: 'Category',
                                    value: product.category,
                                  ),
                                  const SizedBox(height: 14),
                                  _DetailRow(
                                    icon: Icons.scale_outlined,
                                    label: 'Quantity',
                                    value: quantityText,
                                  ),
                                  const SizedBox(height: 14),
                                  _DetailRow(
                                    icon: Icons.location_on_outlined,
                                    label: 'Location',
                                    value: product.fullLocation,
                                  ),
                                  const SizedBox(height: 14),
                                  _DetailRow(
                                    icon: Icons.storefront_outlined,
                                    label: 'Seller',
                                    value: sellerDisplay,
                                  ),
                                  const SizedBox(height: 14),
                                  _DetailRow(
                                    icon: Icons.verified_user_outlined,
                                    label: 'Contact',
                                    value:
                                        product.showSellerNumber &&
                                            product.farmerPhone
                                                .trim()
                                                .isNotEmpty
                                        ? product.isSmsListing
                                              ? product.farmerPhone
                                              : 'Phone number shared by seller'
                                        : 'Chat first to arrange details',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // ── LOCATION CARD (NO MAP) ──
                            GlassContainer(
                              borderRadius: 18,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.map_outlined,
                                    color: AppColors.primaryGreen,
                                    size: 26,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Map location',
                                          style: GoogleFonts.poppins(
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${product.mapSearchAddress}\n'
                                          'View route distance or gas stations along the route.',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Get driving directions',
                                    onPressed: () => _openDirections(context),
                                    icon: const Icon(
                                      Icons.directions_outlined,
                                      color: AppColors.primaryGreen,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip:
                                        'Find gas stations along the route',
                                    onPressed: () =>
                                        _openGasStationsAlongRoute(context),
                                    icon: const Icon(
                                      Icons.local_gas_station_outlined,
                                      color: AppColors.primaryGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 16),
                            Text(
                              'Lango trade tips',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            GlassContainer(
                              borderRadius: 20,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: const [
                                  _TipRow(
                                    icon: Icons.handshake_outlined,
                                    text:
                                        'Meet in a safe public place and inspect items before paying.',
                                  ),
                                  SizedBox(height: 10),
                                  _TipRow(
                                    icon: Icons.receipt_long_outlined,
                                    text:
                                        'Confirm quantity, quality, and final UGX price with the seller.',
                                  ),
                                  SizedBox(height: 10),
                                  _TipRow(
                                    icon: Icons.shield_outlined,
                                    text:
                                        'Avoid sending money in advance to people you do not know.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        _showSafetyActions(context),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          AppColors.deepForestGreen,
                                      backgroundColor: AppColors.harvestYellow,
                                      side: const BorderSide(
                                        color: AppColors.goldenYellow,
                                        width: 1.5,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                    icon: const Icon(Icons.shield_outlined),
                                    label: const Text(
                                      'Safety & listing controls',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _shareListing(context),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.textPrimary,
                                      side: const BorderSide(
                                        color: AppColors.glassBorder,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                    icon: const Icon(Icons.copy_outlined),
                                    label: const Text('Copy details'),
                                  ),
                                ),
                              ],
                            ),
                            if (similar.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              Text(
                                'More like this',
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Other listings you may want to compare',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 250,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: similar.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, index) {
                                    final ProductModel item = similar[index];
                                    return SizedBox(
                                      width: 170,
                                      child: ProductCard(
                                        product: item,
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ProductDetailsScreen(
                                                    product: item,
                                                  ),
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  top: false,
                  child: GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(12),
                    color: AppColors.navBarBackground,
                    child: Row(
                      children: [
                        if (product.showSellerNumber &&
                            product.farmerPhone.trim().isNotEmpty) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _callSeller(context),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(
                                  color: AppColors.glassBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.call_outlined),
                              label: Text(
                                'Call Seller',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          flex:
                              (product.showSellerNumber &&
                                  product.farmerPhone.trim().isNotEmpty)
                              ? 1
                              : 2,
                          child: FilledButton.icon(
                            onPressed: () => _chatWithSeller(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.darkGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: const Icon(Icons.chat_bubble_outline),
                            label: Text(
                              'Chat to enquire',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────── CAPTURE (photo / video) ───────────────
  Future<void> _showCaptureMenu() async {
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF162033),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.image_outlined,
                color: AppColors.primaryGreen,
              ),
              title: const Text(
                'Photo screenshot',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Capture this page as an image',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              onTap: () => Navigator.pop(ctx, 'photo'),
            ),
            ListTile(
              leading: const Icon(
                Icons.videocam_outlined,
                color: AppColors.harvestYellow,
              ),
              title: const Text(
                'Video screenshot',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Record a scrolling video of this page',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              onTap: () => Navigator.pop(ctx, 'video'),
            ),
          ],
        ),
      ),
    );
    if (choice == 'photo') await _capturePhotoScreenshot();
    if (choice == 'video') await _captureVideoScreenshot();
  }

  Future<void> _capturePhotoScreenshot() async {
    try {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
        await Future.delayed(const Duration(milliseconds: 250));
      }

      if (!mounted) return;
      final double pixelRatio = MediaQuery.of(context).devicePixelRatio;

      final Uint8List? image = await _screenshotController.capture(
        delay: const Duration(milliseconds: 50),
        pixelRatio: pixelRatio,
      );

      if (image == null) throw Exception('Failed to capture image');

      final Directory dir = await getTemporaryDirectory();
      final String filePath =
          '${dir.path}/listing_${DateTime.now().millisecondsSinceEpoch}.png';
      final File file = File(filePath);
      await file.writeAsBytes(image);

      if (!mounted) return;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: 'Check out ${product.name} on Buy From Lango!',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'The photo could not be captured. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _captureVideoScreenshot() async {
    if (_isRecordingVideo) return;
    setState(() => _isRecordingVideo = true);

    try {
      // Changed to MoinsenScreenRecording
      await MoinsenScreenRecording.startRecordScreenAndAudio(
        'listing_recording',
      );

      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
        await Future.delayed(const Duration(milliseconds: 400));
        final double maxExtent = _scrollController.position.maxScrollExtent;
        const int steps = 40;
        for (int i = 1; i <= steps; i++) {
          _scrollController.jumpTo(maxExtent * (i / steps));
          await Future.delayed(const Duration(milliseconds: 120));
        }
      }

      // Changed to MoinsenScreenRecording
      final String filePath = await MoinsenScreenRecording.stopRecordScreen;

      if (!mounted) return;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: 'Check out ${product.name} on Buy From Lango!',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'The video could not be captured. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isRecordingVideo = false);
    }
  }

  // ─────────────── helpers (unchanged from your file) ───────────────
  Widget _buildPriceInsight(double average) {
    final double price = product.pricePerKg;
    if (price <= 0 || average <= 0) return const SizedBox.shrink();
    final double diffPct = ((average - price) / average) * 100;
    String label;
    IconData icon;
    Color color;
    if (diffPct >= 10) {
      label =
          'Below typical ${product.category.toLowerCase()} price in this market';
      icon = Icons.trending_down;
      color = AppColors.brightHarvestGreen;
    } else if (diffPct <= -10) {
      label =
          'Above typical ${product.category.toLowerCase()} price — compare options';
      icon = Icons.insights_outlined;
      color = AppColors.goldenYellow;
    } else {
      label = 'Around the usual price for similar listings';
      icon = Icons.balance_outlined;
      color = AppColors.primaryGreen;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderImage() {
    final List<String> imageUrls = product.galleryImageUrls;
    if (imageUrls.isNotEmpty) {
      if (imageUrls.length == 1) {
        return _buildNetworkHeaderImage(imageUrls.first);
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _imagePageController,
            itemCount: imageUrls.length,
            onPageChanged: (int index) {
              setState(() => _currentImageIndex = index);
            },
            itemBuilder: (BuildContext context, int index) =>
                _buildNetworkHeaderImage(imageUrls[index]),
          ),
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(
                imageUrls.length,
                (int index) => Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index == _currentImageIndex
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return _buildFallbackHeader();
  }

  Widget _buildNetworkHeaderImage(String imageUrl) {
    if (imageUrl.trim().isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => _buildFallbackHeader(),
        errorWidget: (context, url, error) => _buildFallbackHeader(),
      );
    }
    return _buildFallbackHeader();
  }

  Widget _buildFallbackHeader() {
    IconData icon = Icons.shopping_bag;
    Color color = AppColors.primaryGreen;

    switch (product.category) {
      case 'Crops':
        icon = Icons.grass;
        color = AppColors.brightHarvestGreen;
        break;
      case 'Livestock':
        icon = Icons.pets;
        color = AppColors.goldenYellow;
        break;
      case 'Services':
        icon = Icons.handyman;
        color = AppColors.darkGreen;
        break;
      case 'Tools':
        icon = Icons.build;
        color = AppColors.primaryGreen;
        break;
      case 'Jobs':
        icon = Icons.work;
        color = AppColors.deepForestGreen;
        break;
      default:
        icon = Icons.shopping_bag;
        color = AppColors.primaryGreen;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.3),
            AppColors.deepForestGreen.withValues(alpha: 0.6),
          ],
        ),
      ),
      child: Center(child: Icon(icon, size: 96, color: color)),
    );
  }

  Future<void> _shareListing(BuildContext context) async {
    final String text =
        (StringBuffer()
              ..writeln(product.name)
              ..writeln('${product.pricePerKg.toStringAsFixed(0)} UGX')
              ..writeln('Quantity: ${product.quantity} ${product.unit}')
              ..writeln('Location: ${product.fullLocation}')
              ..writeln('Category: ${product.category}')
              ..write('Shared from Buy From Lango'))
            .toString();
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Listing details copied to clipboard.')),
    );
  }

  Future<void> _showSafetyActions(BuildContext context) async {
    final MarketProvider market = context.read<MarketProvider>();
    final bool blocked = market.isSellerBlocked(product);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF162033),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Safety & listing controls',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Use these controls to protect yourself and improve marketplace quality.',
                  style: GoogleFonts.inter(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.flag_outlined,
                    color: AppColors.primaryGreen,
                  ),
                  title: const Text(
                    'Report this listing',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  subtitle: const Text(
                    'Flag misleading, unsafe, or inappropriate content for review.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await market.hideListing(product.id);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Listing reported and hidden from your feed. Contact support for urgent safety concerns.',
                        ),
                      ),
                    );
                    Navigator.of(context).maybePop();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.visibility_off_outlined,
                    color: AppColors.textPrimary,
                  ),
                  title: const Text(
                    'Hide this listing',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  subtitle: const Text(
                    'Remove it from your marketplace view on this device.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await market.hideListing(product.id);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Listing hidden from your feed.'),
                      ),
                    );
                    Navigator.of(context).maybePop();
                  },
                ),
                ListTile(
                  leading: Icon(
                    blocked ? Icons.person_add_alt_1 : Icons.block_outlined,
                    color: blocked
                        ? AppColors.primaryGreen
                        : Colors.orangeAccent,
                  ),
                  title: Text(
                    blocked ? 'Unblock this seller' : 'Block this seller',
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                  subtitle: Text(
                    blocked
                        ? 'Allow listings from this seller to appear again.'
                        : 'Hide current and future listings from this seller on this device.',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    if (blocked) {
                      await market.unblockSeller(product);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Seller unblocked.')),
                      );
                    } else {
                      await market.blockSeller(product);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Seller blocked. Their listings are hidden on this device.',
                          ),
                        ),
                      );
                      Navigator.of(context).maybePop();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _requireSignIn(BuildContext context) {
    if (context.read<AuthProvider>().isSignedIn) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Sign in to make an offer or place an order.'),
        action: SnackBarAction(
          label: 'Sign In',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<bool>(builder: (_) => const SignInScreen())),
        ),
      ),
    );
    return false;
  }

  Future<void> _makeOffer(BuildContext context) async {
    if (!_requireSignIn(context)) return;
    final bool isJob = product.category.trim().toLowerCase() == 'jobs';
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController amountController = TextEditingController(
      text: product.pricePerKg > 0 ? product.pricePerKg.toStringAsFixed(0) : '',
    );
    final TextEditingController messageController = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Make an offer'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amountController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: isJob
                      ? 'Proposed pay (UGX per ${product.unit})'
                      : 'Offer price (UGX per ${product.unit.trim().isEmpty ? 'unit' : product.unit})',
                ),
                validator: (String? value) {
                  final double? amount = double.tryParse(value?.trim() ?? '');
                  return amount != null && amount > 0
                      ? null
                      : 'Enter an offer greater than zero.';
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: messageController,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message to seller (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Send offer'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      amountController.dispose();
      messageController.dispose();
      return;
    }

    try {
      await MarketplaceRequestRepository().createOffer(
        listingId: product.id,
        amount: double.parse(amountController.text.trim()),
        message: messageController.text.trim(),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offer sent. Waiting for the seller.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                error,
                fallback: 'The offer could not be sent. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      amountController.dispose();
      messageController.dispose();
    }
  }

  Future<void> _placeOrder(BuildContext context) async {
    if (!_requireSignIn(context)) return;
    final bool isJob = product.category.trim().toLowerCase() == 'jobs';
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController quantityController = TextEditingController(
      text: '1',
    );
    final TextEditingController messageController = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(isJob ? 'Apply for this job' : 'Place an order'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isJob)
                Text(
                  'Your application will be sent to the job poster. '
                  'Discuss pay and details with them before agreeing.',
                )
              else ...[
                Text(
                  'Listed price: ${product.pricePerKg.toStringAsFixed(0)} UGX '
                  'per ${product.unit}. Payment is arranged with the seller.',
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: quantityController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantity (${product.unit})',
                  ),
                  validator: (String? value) {
                    final double? quantity = double.tryParse(
                      value?.trim() ?? '',
                    );
                    return quantity != null && quantity > 0
                        ? null
                        : 'Enter a quantity greater than zero.';
                  },
                ),
              ],
              const SizedBox(height: 8),
              TextFormField(
                controller: messageController,
                maxLength: 1000,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isJob
                      ? 'Application message'
                      : 'Message to seller (optional)',
                ),
                validator: isJob && (messageController.text.trim().isEmpty)
                    ? (String? value) => value == null || value.trim().isEmpty
                          ? 'Add a short application message.'
                          : null
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: Text(isJob ? 'Send application' : 'Send order request'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      quantityController.dispose();
      messageController.dispose();
      return;
    }

    try {
      await MarketplaceRequestRepository().createOrder(
        listingId: product.id,
        quantity: isJob ? 1 : double.parse(quantityController.text.trim()),
        message: messageController.text.trim(),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isJob
                  ? 'Application sent. Waiting for the poster.'
                  : 'Order request sent. Waiting for the seller.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                error,
                fallback: 'The request could not be sent. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      quantityController.dispose();
      messageController.dispose();
    }
  }

  Future<void> _callSeller(BuildContext context) async {
    final String phone = product.farmerPhone.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seller phone number is unavailable.')),
      );
      return;
    }

    final Uri uri = Uri(scheme: 'tel', path: phone);
    final bool launched = await launchUrl(uri);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not start call to $phone')));
    }
  }

  Future<void> _openDirections(BuildContext context) async {
    final Uri uri = Uri.https('www.google.com', '/maps/dir/', <String, String>{
      'api': '1',
      'destination': product.mapSearchAddress,
      'travelmode': 'driving',
    });
    await _launchMapUri(context, uri);
  }

  Future<void> _openGasStationsAlongRoute(BuildContext context) async {
    final Uri uri =
        Uri.https('www.google.com', '/maps/search/', <String, String>{
          'api': '1',
          'query':
              'gas stations along the route from my location to '
              '${product.mapSearchAddress}',
        });
    await _launchMapUri(context, uri);
  }

  Future<void> _launchMapUri(BuildContext context, Uri uri) async {
    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps.')),
        );
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'Google Maps could not be opened. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _deleteListing(BuildContext context) async {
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
    if (confirmed != true || !context.mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'delete_my_listing',
        params: <String, dynamic>{'p_listing_id': product.id},
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Listing deleted.')));
      Navigator.of(context).pop();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'The listing could not be deleted. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _editListing(BuildContext context) async {
    final bool? updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => PostScreen(product: product)),
    );
    if (updated == true && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _chatWithSeller(BuildContext context) async {
    try {
      final String conversationId = await RemoteChatRepository()
          .openProductConversation(product.id);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatDetailScreen(
            conversationId: conversationId,
            title: product.name,
            subtitle: 'Enquiry • ${product.displayLocation}',
            initialDraft: 'Hello, is "${product.name}" still available?',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'The chat could not be opened. Please try again.',
            ),
          ),
        ),
      );
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primaryGreen, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.primaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.text});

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
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
