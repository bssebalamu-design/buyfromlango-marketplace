import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../models/remote_chat_model.dart';
import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../auth/sign_in_screen.dart';
import 'chat_detail_screen.dart';
import '../../services/remote_chat_repository.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  static const int _pageSize = 30;

  final RemoteChatRepository _repository = RemoteChatRepository();
  final ScrollController _scrollController = ScrollController();
  String? _ownerId;
  RealtimeChannel? _inboxChannel;
  List<RemoteChatConversation> _conversations = <RemoteChatConversation>[];
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _loadMoreError;
  bool _showArchived = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? ownerId = context.watch<AuthProvider>().user?.id;
    if (ownerId != _ownerId) {
      _ownerId = ownerId;
      final RealtimeChannel? oldChannel = _inboxChannel;
      _inboxChannel = null;
      if (oldChannel != null) unawaited(_repository.removeChannel(oldChannel));
      _conversations = <RemoteChatConversation>[];
      _hasMore = true;
      if (ownerId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ownerId == _ownerId) unawaited(_loadInbox(ownerId));
        });
        unawaited(_subscribeToInbox(ownerId));
      }
    }
  }

  Future<void> _subscribeToInbox(String ownerId) async {
    try {
      final RealtimeChannel channel = await _repository.watchInbox(() {
        if (mounted && ownerId == _ownerId) unawaited(_loadInbox(ownerId));
      });
      if (!mounted || ownerId != _ownerId) {
        await _repository.removeChannel(channel);
        return;
      }
      _inboxChannel = channel;
    } catch (error) {
      debugPrint('Could not subscribe to inbox updates: $error');
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    final RealtimeChannel? channel = _inboxChannel;
    if (channel != null) unawaited(_repository.removeChannel(channel));
    super.dispose();
  }

  Future<void> _loadInbox(String ownerId, {bool loadMore = false}) async {
    if (loadMore && (_loadingMore || !_hasMore)) return;
    setState(() {
      if (loadMore) {
        _loadingMore = true;
        _loadMoreError = null;
      } else {
        _loading = true;
        _error = null;
        _loadMoreError = null;
      }
    });
    try {
      final int requestedLimit = loadMore
          ? _pageSize
          : (_conversations.length > _pageSize
                ? _conversations.length
                : _pageSize);
      final List<RemoteChatConversation> conversations = await _repository
          .loadInbox(
            limit: requestedLimit,
            offset: loadMore ? _conversations.length : 0,
          );
      if (!mounted || ownerId != _ownerId) return;
      setState(() {
        if (loadMore) {
          final Set<String> ids = _conversations
              .map((RemoteChatConversation item) => item.id)
              .toSet();
          _conversations = <RemoteChatConversation>[
            ..._conversations,
            ...conversations.where(
              (RemoteChatConversation item) => ids.add(item.id),
            ),
          ];
        } else {
          _conversations = conversations;
        }
        _hasMore = conversations.length == requestedLimit;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      debugPrint('Could not load private inbox: $error');
      if (!mounted || ownerId != _ownerId) return;
      setState(() {
        if (loadMore) {
          _loadMoreError = friendlyErrorMessage(
            error,
            fallback:
                'More conversations could not be loaded. Please try again.',
          );
          _loadingMore = false;
        } else {
          _error = friendlyErrorMessage(
            error,
            fallback:
                'Your conversations could not be loaded. Please try again.',
          );
          _loading = false;
        }
      });
    }
  }

  Future<void> _setArchived(
    String ownerId,
    RemoteChatConversation conversation,
    bool archived,
  ) async {
    try {
      await _repository.setInboxSettings(
        conversationId: conversation.id,
        archived: archived,
      );
      await _loadInbox(ownerId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback:
                  'The conversation could not be updated. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _editTag(
    String ownerId,
    RemoteChatConversation conversation,
  ) async {
    final TextEditingController controller = TextEditingController(
      text: conversation.tag ?? '',
    );
    final String? tag = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Label conversation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'e.g. Follow up'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (tag == null || !mounted) return;

    try {
      await _repository.setInboxSettings(
        conversationId: conversation.id,
        tag: tag,
        clearTag: tag.isEmpty,
      );
      await _loadInbox(ownerId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'We could not save this label. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _hideConversation(
    String ownerId,
    RemoteChatConversation conversation,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text('Remove conversation from your inbox?'),
            content: const Text(
              'This only hides it from your inbox. The other participant keeps their copy.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    try {
      await _repository.setInboxSettings(
        conversationId: conversation.id,
        hidden: true,
      );
      await _loadInbox(ownerId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback:
                  'We could not remove this conversation. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final String? ownerId = auth.user?.id;
    if (ownerId == null) return _buildSignInPrompt(context);

    final List<RemoteChatConversation> visible = _conversations
        .where(
          (RemoteChatConversation conversation) =>
              !conversation.hidden && conversation.archived == _showArchived,
        )
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your private inbox',
                      style: GoogleFonts.poppins(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh inbox',
                    onPressed: () => _loadInbox(ownerId),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              Text(
                'Only the listing owner and the person who starts a chat can read it.',
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                segments: const <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Inbox'),
                    icon: Icon(Icons.forum_outlined),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Archived'),
                    icon: Icon(Icons.archive_outlined),
                  ),
                ],
                selected: <bool>{_showArchived},
                showSelectedIcon: false,
                onSelectionChanged: (Set<bool> selection) {
                  if (selection.isNotEmpty) {
                    setState(() => _showArchived = selection.first);
                  }
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? _buildError(ownerId)
                    : visible.isEmpty && !_hasMore
                    ? _buildEmptyState()
                    : ScrollEdgeButtons(
                        controller: _scrollController,
                        bottomOffset: 12,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (ScrollNotification notification) {
                            if (notification.metrics.axis == Axis.vertical &&
                                notification.metrics.extentAfter < 450) {
                              _loadInbox(ownerId, loadMore: true);
                            }
                            return false;
                          },
                          child: ListView.separated(
                            controller: _scrollController,
                            itemCount:
                                visible.length +
                                (_hasMore || _loadMoreError != null ? 1 : 0),
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              if (index == visible.length) {
                                if (_loadingMore) {
                                  return const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                return Center(
                                  child: TextButton(
                                    onPressed: () =>
                                        _loadInbox(ownerId, loadMore: true),
                                    child: Text(
                                      _loadMoreError == null
                                          ? 'Load more conversations'
                                          : 'Retry loading conversations',
                                    ),
                                  ),
                                );
                              }
                              final RemoteChatConversation conversation =
                                  visible[index];
                              return _buildConversationTile(
                                ownerId,
                                conversation,
                              );
                            },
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

  Widget _buildConversationTile(
    String ownerId,
    RemoteChatConversation conversation,
  ) {
    return GlassContainer(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryGreen.withValues(alpha: 0.12),
            ),
            child: const Icon(
              Icons.forum_outlined,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () async {
                await _repository.markConversationRead(conversation.id);
                if (!mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatDetailScreen(
                      conversationId: conversation.id,
                      title: conversation.title,
                      subtitle: 'Private listing conversation',
                    ),
                  ),
                );
                if (mounted) await _loadInbox(ownerId);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _previewText(conversation),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    if (conversation.tag != null) ...[
                      const SizedBox(height: 5),
                      _TagPill(label: conversation.tag!),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timeago.format(conversation.updatedAt),
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Conversation actions',
                onSelected: (String action) {
                  switch (action) {
                    case 'archive':
                      _setArchived(ownerId, conversation, true);
                      break;
                    case 'unarchive':
                      _setArchived(ownerId, conversation, false);
                      break;
                    case 'tag':
                      _editTag(ownerId, conversation);
                      break;
                    case 'hide':
                      _hideConversation(ownerId, conversation);
                      break;
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: _showArchived ? 'unarchive' : 'archive',
                    child: ListTile(
                      leading: Icon(
                        _showArchived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                      ),
                      title: Text(_showArchived ? 'Restore' : 'Archive'),
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'tag',
                    child: ListTile(
                      leading: Icon(Icons.sell_outlined),
                      title: Text('Tag'),
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'hide',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Remove from inbox'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _previewText(RemoteChatConversation conversation) {
    if (conversation.preview.isNotEmpty) return conversation.preview;
    return switch (conversation.previewKind) {
      'photo' => 'Photo',
      'video' => 'Video',
      'video_note' => 'Video note',
      'audio' => 'Audio',
      'audio_note' => 'Voice note',
      _ => 'New listing conversation',
    };
  }

  Widget _buildError(String ownerId) {
    return Center(
      child: GlassContainer(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.errorRed),
            const SizedBox(height: 8),
            Text(
              'Could not load your inbox.',
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _loadInbox(ownerId),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: GlassContainer(
        borderRadius: 22,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.forum_outlined,
              size: 42,
              color: AppColors.primaryGreen,
            ),
            const SizedBox(height: 10),
            Text(
              _showArchived ? 'Nothing archived' : 'No conversations yet',
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _showArchived
                  ? 'Archived conversations stay tucked away until you restore them.'
                  : 'Open a listing and message its owner to start a private chat.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInPrompt(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: Center(
          child: GlassContainer(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 42,
                  color: AppColors.primaryGreen,
                ),
                const SizedBox(height: 10),
                Text(
                  'Sign in to view your inbox',
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SignInScreen(),
                    ),
                  ),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.harvestYellow.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: AppColors.textPrimary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
