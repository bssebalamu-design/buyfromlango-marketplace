import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/marketplace_request.dart';
import '../../providers/auth_provider.dart';
import '../../services/marketplace_request_repository.dart';
import '../../services/remote_chat_repository.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/glass_container.dart';
import '../chats/chat_detail_screen.dart';

class MarketplaceRequestsScreen extends StatefulWidget {
  const MarketplaceRequestsScreen({super.key});

  @override
  State<MarketplaceRequestsScreen> createState() =>
      _MarketplaceRequestsScreenState();
}

class _MarketplaceRequestsScreenState extends State<MarketplaceRequestsScreen> {
  final MarketplaceRequestRepository _repository =
      MarketplaceRequestRepository();
  List<MarketplaceRequest> _requests = <MarketplaceRequest>[];
  bool _loading = true;
  String? _error;
  String? _busyRequestId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<MarketplaceRequest> requests = await _repository.loadMine();
      if (!mounted) return;
      setState(() => _requests = requests);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Orders and offers could not be loaded. Please try again.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(MarketplaceRequest request, String status) async {
    setState(() => _busyRequestId = request.id);
    try {
      await _repository.updateStatus(requestId: request.id, status: status);
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'The request could not be updated. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyRequestId = null);
    }
  }

  Future<void> _openChat(MarketplaceRequest request) async {
    try {
      final String conversationId = await RemoteChatRepository()
          .openProductConversation(request.listingId);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ChatDetailScreen(
            conversationId: conversationId,
            title: request.listingTitle,
            subtitle: 'Marketplace request',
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
              fallback: 'The listing chat could not be opened.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? currentUserId = context.watch<AuthProvider>().user?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Orders & Offers')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          top: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _MessageView(message: _error!, onRetry: _load)
              : _requests.isEmpty
              ? const _MessageView(
                  message:
                      'Orders and offers you send or receive will appear here.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _requests.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (BuildContext context, int index) {
                      final MarketplaceRequest request = _requests[index];
                      return _RequestCard(
                        request: request,
                        isIncoming: request.sellerId == currentUserId,
                        busy: _busyRequestId == request.id,
                        onStatusChanged: (String status) =>
                            _updateStatus(request, status),
                        onOpenChat: () => _openChat(request),
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.isIncoming,
    required this.busy,
    required this.onStatusChanged,
    required this.onOpenChat,
  });

  final MarketplaceRequest request;
  final bool isIncoming;
  final bool busy;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final bool isJob = request.listingCategory.toLowerCase() == 'jobs';
    final String kind = request.isOffer
        ? 'Offer'
        : isJob
        ? 'Job application'
        : 'Order';
    final bool canRespond = isIncoming && request.status == 'pending';
    final bool canCancel = !isIncoming && request.status == 'pending';
    final bool canComplete = request.isOrder && request.status == 'accepted';
    final String amountText =
        'UGX ${request.unitPrice.toStringAsFixed(0)} per ${request.unit}';
    final String details = request.isOffer
        ? 'Offer: $amountText'
        : isJob
        ? 'Application for ${request.listingCategory} - Expected pay: '
              'UGX ${request.unitPrice.toStringAsFixed(0)}'
        : 'Quantity: ${_quantityText(request.quantity)} ${request.unit}\n'
              'Asking price: $amountText';

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$kind ${isIncoming ? 'received' : 'sent'}',
                      style: GoogleFonts.inter(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      request.listingTitle,
                      style: GoogleFonts.poppins(
                        color: AppColors.primaryText,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusChip(status: request.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            details,
            style: GoogleFonts.inter(color: AppColors.primaryText, height: 1.4),
          ),
          if (request.message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              request.message,
              style: GoogleFonts.inter(
                color: AppColors.secondaryText,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : onOpenChat,
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Chat'),
              ),
              if (canRespond) ...[
                OutlinedButton(
                  onPressed: busy ? null : () => onStatusChanged('declined'),
                  child: const Text('Decline'),
                ),
                FilledButton(
                  onPressed: busy ? null : () => onStatusChanged('accepted'),
                  child: const Text('Accept'),
                ),
              ],
              if (canCancel)
                OutlinedButton(
                  onPressed: busy ? null : () => onStatusChanged('cancelled'),
                  child: const Text('Cancel request'),
                ),
              if (canComplete)
                FilledButton(
                  onPressed: busy ? null : () => onStatusChanged('completed'),
                  child: const Text('Mark complete'),
                ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _quantityText(double? quantity) {
    if (quantity == null) return '1';
    return quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toString();
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final String label = status.isEmpty
        ? 'Pending'
        : '${status[0].toUpperCase()}${status.substring(1)}';
    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      backgroundColor: AppColors.primaryGreen.withValues(alpha: 0.12),
      labelStyle: const TextStyle(
        color: AppColors.darkGreen,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide.none,
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.secondaryText),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}
