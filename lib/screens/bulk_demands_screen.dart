import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_provider.dart';
import '../services/remote_chat_repository.dart';
import '../utils/constants.dart';
import '../utils/listing_options.dart';
import '../utils/friendly_error.dart';
import '../widgets/glass_container.dart';
import '../widgets/scroll_edge_buttons.dart';
import 'auth/sign_in_screen.dart';
import 'chats/chat_detail_screen.dart';

class BulkDemand {
  const BulkDemand({
    required this.id,
    required this.productName,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.targetPrice,
    required this.district,
    required this.buyerName,
    required this.buyerPhone,
    required this.buyerAddress,
    required this.buyerUserId,
  });

  final String id;
  final String productName;
  final String description;
  final double quantity;
  final String unit;
  final double targetPrice;
  final String district;
  final String buyerName;
  final String buyerPhone;
  final String buyerAddress;
  final String? buyerUserId;

  factory BulkDemand.fromRow(Map<String, dynamic> row) {
    return BulkDemand(
      id: row['id']?.toString() ?? '',
      productName: row['product_name']?.toString() ?? 'Bulk demand',
      description: row['description']?.toString() ?? '',
      quantity: double.tryParse(row['quantity']?.toString() ?? '') ?? 0,
      unit: row['unit']?.toString() ?? 'KG',
      targetPrice: double.tryParse(row['target_price']?.toString() ?? '') ?? 0,
      district: row['district']?.toString().trim().isNotEmpty == true
          ? row['district'].toString()
          : 'Lango',
      buyerName: row['buyer_name']?.toString() ?? '',
      buyerPhone: row['buyer_phone']?.toString() ?? '',
      buyerAddress: row['buyer_address']?.toString() ?? '',
      buyerUserId: row['buyer_user_id']?.toString(),
    );
  }
}

class BulkDemandsScreen extends StatefulWidget {
  const BulkDemandsScreen({super.key});

  @override
  State<BulkDemandsScreen> createState() => _BulkDemandsScreenState();
}

class _BulkDemandsScreenState extends State<BulkDemandsScreen> {
  static const int _pageSize = 30;

  final ScrollController _scrollController = ScrollController();
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _loadMoreError;
  List<BulkDemand> _demands = const <BulkDemand>[];
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _subscribe();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    final RealtimeChannel? channel = _channel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadingMore = false;
      _hasMore = true;
      _error = null;
      _loadMoreError = null;
    });
    try {
      final List<dynamic> rows = await Supabase.instance.client
          .from('bulk_demands')
          .select(
            'id, buyer_user_id, product_name, description, quantity, unit, target_price, district, buyer_name, buyer_phone, buyer_address, status',
          )
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .range(0, _pageSize - 1);
      if (!mounted) return;
      setState(() {
        _demands = rows
            .whereType<Map<String, dynamic>>()
            .map(BulkDemand.fromRow)
            .toList();
        _hasMore = rows.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Bulk demands could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final List<dynamic> rows = await Supabase.instance.client
          .from('bulk_demands')
          .select(
            'id, buyer_user_id, product_name, description, quantity, unit, target_price, district, buyer_name, buyer_phone, buyer_address, status',
          )
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .range(_demands.length, _demands.length + _pageSize - 1);
      if (!mounted) return;
      setState(() {
        _demands = <BulkDemand>[
          ..._demands,
          ...rows.whereType<Map<String, dynamic>>().map(BulkDemand.fromRow),
        ];
        _hasMore = rows.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _loadMoreError = friendlyErrorMessage(
          error,
          fallback: 'More demands could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _subscribe() async {
    try {
      final RealtimeChannel channel = Supabase.instance.client
          .channel('bulk-demands-active')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bulk_demands',
            callback: (_) {
              if (mounted) _load();
            },
          );
      channel.subscribe();
      if (!mounted) {
        await Supabase.instance.client.removeChannel(channel);
        return;
      }
      _channel = channel;
    } catch (_) {
      // The screen remains usable with manual refresh if realtime is unavailable.
    }
  }

  Future<void> _postDemand({BulkDemand? demand}) async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (!auth.isSignedIn) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SignInScreen()));
      return;
    }

    final AppUser buyer = auth.user!;
    final TextEditingController productController = TextEditingController(
      text: demand?.productName ?? '',
    );
    final TextEditingController descriptionController = TextEditingController(
      text: demand?.description ?? '',
    );
    final TextEditingController quantityController = TextEditingController(
      text: demand?.quantity.toString() ?? '',
    );
    final TextEditingController priceController = TextEditingController(
      text: demand?.targetPrice.toString() ?? '',
    );
    final TextEditingController districtController = TextEditingController(
      text:
          demand?.district ??
          (buyer.location.trim().isNotEmpty ? buyer.location : 'Lira'),
    );
    final TextEditingController buyerNameController = TextEditingController(
      text:
          demand?.buyerName ??
          (buyer.name.trim() == buyer.phone.trim() ? '' : buyer.name.trim()),
    );
    final TextEditingController buyerPhoneController = TextEditingController(
      text: demand?.buyerPhone ?? buyer.phone,
    );
    final TextEditingController buyerAddressController = TextEditingController(
      text: demand?.buyerAddress ?? buyer.location,
    );
    String unit = demand?.unit ?? 'KG';
    bool isSubmitting = false;

    final bool? posted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 12,
                right: 12,
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 12,
              ),
              child: GlassContainer(
                borderRadius: 24,
                padding: const EdgeInsets.all(16),
                color: AppColors.white.withValues(alpha: 0.96),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                demand == null
                                    ? 'Post bulk demand'
                                    : 'Edit bulk demand',
                                style: GoogleFonts.poppins(
                                  color: AppColors.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  Navigator.pop(sheetContext, false),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: productController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Product',
                            hintText: 'e.g. Maize',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: descriptionController,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            hintText:
                                'Quality, delivery needs, or other requirements',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: quantityController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Quantity',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: unit,
                                decoration: const InputDecoration(
                                  labelText: 'Unit',
                                ),
                                items: ListingOptions.units
                                    .map(
                                      (String value) =>
                                          DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(value),
                                          ),
                                    )
                                    .toList(),
                                onChanged: (String? value) {
                                  if (value != null) {
                                    setSheetState(() => unit = value);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Target price (UGX)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: districtController,
                          decoration: const InputDecoration(
                            labelText: 'District',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Buyer contact details',
                          style: GoogleFonts.poppins(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: buyerNameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Buyer name',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: buyerPhoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Contact phone',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: buyerAddressController,
                          textCapitalization: TextCapitalization.words,
                          minLines: 2,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Address / delivery location',
                            hintText: 'Village, parish, or nearby landmark',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your contact details will be visible to people viewing this active demand.',
                          style: GoogleFonts.inter(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final String product = productController
                                        .text
                                        .trim();
                                    final String description =
                                        descriptionController.text.trim();
                                    final double quantity =
                                        double.tryParse(
                                          quantityController.text.trim(),
                                        ) ??
                                        0;
                                    final double targetPrice =
                                        double.tryParse(
                                          priceController.text.trim(),
                                        ) ??
                                        0;
                                    final String district = districtController
                                        .text
                                        .trim();
                                    final String buyerName = buyerNameController
                                        .text
                                        .trim();
                                    final String buyerPhone =
                                        buyerPhoneController.text.trim();
                                    final String buyerAddress =
                                        buyerAddressController.text.trim();
                                    if (product.isEmpty ||
                                        description.isEmpty ||
                                        quantity <= 0 ||
                                        targetPrice <= 0 ||
                                        district.isEmpty ||
                                        buyerName.isEmpty ||
                                        buyerPhone.isEmpty ||
                                        buyerAddress.isEmpty) {
                                      ScaffoldMessenger.of(
                                        sheetContext,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Complete the demand and buyer contact details.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    setSheetState(() => isSubmitting = true);
                                    bool submitted = false;
                                    try {
                                      if (demand != null) {
                                        final Map<String, dynamic>? updated =
                                            await Supabase.instance.client
                                                .from('bulk_demands')
                                                .update(<String, dynamic>{
                                                  'buyer_name': buyerName,
                                                  'buyer_phone': buyerPhone,
                                                  'buyer_address': buyerAddress,
                                                  'product_name': product,
                                                  'description': description,
                                                  'quantity': quantity,
                                                  'unit': unit,
                                                  'target_price': targetPrice,
                                                  'district': district,
                                                })
                                                .eq('id', demand.id)
                                                .eq('buyer_user_id', buyer.id)
                                                .select('id')
                                                .maybeSingle();
                                        if (updated == null) {
                                          throw StateError(
                                            'This demand could not be updated. It may have been removed or is no longer yours.',
                                          );
                                        }
                                      } else {
                                        await Supabase.instance.client
                                            .from('bulk_demands')
                                            .insert(<String, dynamic>{
                                              'buyer_user_id': buyer.id,
                                              'buyer_name': buyerName,
                                              'buyer_phone': buyerPhone,
                                              'buyer_address': buyerAddress,
                                              'product_name': product,
                                              'description': description,
                                              'quantity': quantity,
                                              'unit': unit,
                                              'target_price': targetPrice,
                                              'district': district,
                                              'status': 'active',
                                            });
                                      }
                                      if (sheetContext.mounted) {
                                        submitted = true;
                                        Navigator.pop(sheetContext, true);
                                      }
                                    } catch (error) {
                                      if (!sheetContext.mounted) return;
                                      ScaffoldMessenger.of(
                                        sheetContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            friendlyErrorMessage(
                                              error,
                                              fallback: demand == null
                                                  ? 'The demand could not be published. Please try again.'
                                                  : 'Your changes could not be saved. Please try again.',
                                            ),
                                          ),
                                        ),
                                      );
                                    } finally {
                                      if (!submitted && sheetContext.mounted) {
                                        setSheetState(
                                          () => isSubmitting = false,
                                        );
                                      }
                                    }
                                  },
                            child: isSubmitting
                                ? const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text('Publishing...'),
                                    ],
                                  )
                                : Text(
                                    demand == null
                                        ? 'Publish demand'
                                        : 'Save changes',
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    // Controllers are intentionally NOT disposed here to avoid
    // "used after being disposed" exceptions during the sheet closing animation.

    if (posted == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              demand == null
                  ? 'Bulk demand published successfully.'
                  : 'Bulk demand updated successfully.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _openDemandChat(BulkDemand demand) async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (!auth.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to chat with this buyer.')),
      );
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SignInScreen()));
      return;
    }

    try {
      final String conversationId = await RemoteChatRepository()
          .openBulkDemandConversation(demand.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatDetailScreen(
            conversationId: conversationId,
            title: demand.productName,
            subtitle: 'Private buyer demand conversation',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'The buyer chat could not be opened. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final String? currentUserId = auth.user?.id;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bulk Buyers',
                        style: GoogleFonts.poppins(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh demands',
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? _buildError()
                    : _demands.isEmpty
                    ? _buildEmpty()
                    : ScrollEdgeButtons(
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
                          child: RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                              itemCount:
                                  _demands.length +
                                  (_hasMore || _loadMoreError != null ? 1 : 0),
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (BuildContext context, int index) {
                                if (index == _demands.length) {
                                  return _buildLoadMoreFooter();
                                }
                                final BulkDemand demand = _demands[index];
                                final bool isOwnDemand =
                                    currentUserId != null &&
                                    demand.buyerUserId == currentUserId;
                                return _DemandCard(
                                  demand: demand,
                                  isOwnDemand: isOwnDemand,
                                  onEdit: isOwnDemand
                                      ? () => _postDemand(demand: demand)
                                      : null,
                                  onChat:
                                      isOwnDemand || demand.buyerUserId == null
                                      ? null
                                      : () => _openDemandChat(demand),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: auth.isSignedIn
          ? FloatingActionButton.extended(
              onPressed: _postDemand,
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Post demand'),
            )
          : null,
    );
  }

  Widget _buildLoadMoreFooter() {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Center(
      child: TextButton(
        onPressed: _loadMore,
        child: Text(
          _loadMoreError == null
              ? 'Load more demands'
              : 'Retry loading demands',
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.errorRed),
              const SizedBox(height: 8),
              Text(
                'Could not load bulk demands',
                style: GoogleFonts.poppins(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _error ?? '',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          borderRadius: 24,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 44,
                color: AppColors.primaryGreen,
              ),
              const SizedBox(height: 10),
              Text(
                'No active bulk demands',
                style: GoogleFonts.poppins(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemandCard extends StatefulWidget {
  const _DemandCard({
    required this.demand,
    required this.isOwnDemand,
    required this.onEdit,
    required this.onChat,
  });

  final BulkDemand demand;
  final bool isOwnDemand;
  final VoidCallback? onEdit;
  final VoidCallback? onChat;

  @override
  State<_DemandCard> createState() => _DemandCardState();
}

class _DemandCardState extends State<_DemandCard> {
  bool _showPhone = false;

  Future<void> _launchContact(String scheme) async {
    final String phone = widget.demand.buyerPhone.trim();
    if (phone.isEmpty) return;
    if (kIsWeb) {
      _showLaunchError(scheme);
      return;
    }
    try {
      final bool launched = await launchUrl(Uri(scheme: scheme, path: phone));
      if (!launched && mounted) _showLaunchError(scheme);
    } catch (error) {
      debugPrint('Could not launch $scheme for demand contact: $error');
      if (mounted) _showLaunchError(scheme);
    }
  }

  void _showLaunchError(String scheme) {
    final String message = kIsWeb
        ? scheme == 'sms'
              ? 'SMS is not available in a browser. Use a phone.'
              : 'Phone calls are not available in a browser.'
        : 'Could not open the ${scheme == 'tel' ? 'phone' : 'SMS'} app on this device.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _detailLine(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.primaryGreen),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                ),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: value.isEmpty ? 'Not provided' : value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phoneLine(bool hasPhone) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          const Icon(
            Icons.phone_outlined,
            size: 16,
            color: AppColors.primaryGreen,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                ),
                children: [
                  const TextSpan(
                    text: 'Phone: ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: !hasPhone
                        ? 'Not provided'
                        : _showPhone
                        ? widget.demand.buyerPhone
                        : 'Hidden',
                  ),
                ],
              ),
            ),
          ),
          if (hasPhone)
            IconButton(
              tooltip: _showPhone
                  ? 'Hide contact number'
                  : 'Show contact number',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _showPhone = !_showPhone),
              icon: Icon(
                _showPhone
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: AppColors.primaryGreen,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BulkDemand demand = widget.demand;
    final bool hasPhone = demand.buyerPhone.trim().isNotEmpty;
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.shopping_basket_outlined,
                  color: AppColors.primaryGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  demand.productName,
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoPill(
                icon: Icons.scale_outlined,
                label:
                    '${demand.quantity.toStringAsFixed(demand.quantity.truncateToDouble() == demand.quantity ? 0 : 1)} ${demand.unit}',
              ),
              _InfoPill(
                icon: Icons.payments_outlined,
                label:
                    '${demand.targetPrice.toStringAsFixed(demand.targetPrice.truncateToDouble() == demand.targetPrice ? 0 : 2)} UGX',
              ),
              _InfoPill(
                icon: Icons.location_on_outlined,
                label: demand.district,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Description',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            demand.description.isEmpty
                ? 'No description provided'
                : demand.description,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderGreen),
          const SizedBox(height: 10),
          _detailLine(Icons.person_outline, 'Buyer', demand.buyerName),
          _phoneLine(hasPhone),
          _detailLine(
            Icons.location_on_outlined,
            'Address',
            demand.buyerAddress,
          ),
          if (widget.isOwnDemand || widget.onChat != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.isOwnDemand)
                  OutlinedButton.icon(
                    onPressed: widget.onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit demand'),
                  ),
                if (demand.buyerUserId != null)
                  if (!widget.isOwnDemand)
                    OutlinedButton.icon(
                      onPressed: widget.onChat,
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: const Text('Chat'),
                    ),
                if (!widget.isOwnDemand) ...[
                  OutlinedButton.icon(
                    onPressed: hasPhone ? () => _launchContact('tel') : null,
                    icon: const Icon(Icons.call_outlined, size: 16),
                    label: const Text('Call'),
                  ),
                  OutlinedButton.icon(
                    onPressed: hasPhone ? () => _launchContact('sms') : null,
                    icon: const Icon(Icons.sms_outlined, size: 16),
                    label: const Text('SMS'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryGreen),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
