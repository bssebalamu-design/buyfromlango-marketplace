import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/remote_chat_model.dart';
import '../../services/remote_chat_repository.dart';
import '../../utils/constants.dart';
import '../../utils/friendly_error.dart';
import '../../widgets/scroll_edge_buttons.dart';

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({
    super.key,
    required this.conversationId,
    required this.title,
    required this.subtitle,
    this.initialDraft,
  });

  final String conversationId;
  final String title;
  final String subtitle;
  final String? initialDraft;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  static const int _messagePageSize = 50;

  final RemoteChatRepository _repository = RemoteChatRepository();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  RemoteChatConversation? _conversation;
  List<RemoteChatMessage> _messages = <RemoteChatMessage>[];
  RemoteChatMessage? _replyingTo;
  RealtimeChannel? _channel;
  bool _loading = true;
  bool _saving = false;
  bool _recording = false;
  bool _loadingOlder = false;
  bool _hasMoreMessages = true;
  String? _error;
  String? _loadOlderError;
  final Map<String, Future<String>> _signedUrlRequests =
      <String, Future<String>>{};

  @override
  void initState() {
    super.initState();
    _messageController.text = widget.initialDraft ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadConversation();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    if (_recording) unawaited(_recorder.stop());
    unawaited(_recorder.dispose());
    unawaited(_audioPlayer.dispose());
    final RealtimeChannel? channel = _channel;
    if (channel != null) unawaited(_repository.removeChannel(channel));
    super.dispose();
  }

  Future<void> _loadConversation() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final RemoteChatConversation conversation = await _repository
          .loadConversation(widget.conversationId);
      final List<RemoteChatMessage> messages = await _repository.loadMessages(
        widget.conversationId,
        limit: _messagePageSize,
      );
      await _repository.markConversationRead(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _conversation = conversation;
        _messages = messages;
        _hasMoreMessages = messages.length == _messagePageSize;
        _loading = false;
      });
      _channel ??= _repository.watchMessages(
        widget.conversationId,
        _refreshMessages,
      );
      _scrollToLatest();
    } catch (error) {
      debugPrint('Could not open private conversation: $error');
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          error,
          fallback: 'This conversation could not be opened. Please try again.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _refreshMessages() async {
    try {
      final int limit = _messages.length < _messagePageSize
          ? _messagePageSize
          : _messages.length;
      final List<RemoteChatMessage> messages = await _repository.loadMessages(
        widget.conversationId,
        limit: limit,
      );
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _hasMoreMessages = messages.length == limit;
      });
      _scrollToLatest();
    } catch (error) {
      debugPrint('Could not refresh chat messages: $error');
    }
  }

  Future<void> _loadOlderMessages() async {
    if (_loadingOlder || !_hasMoreMessages) return;
    setState(() {
      _loadingOlder = true;
      _loadOlderError = null;
    });
    try {
      final List<RemoteChatMessage> older = await _repository.loadMessages(
        widget.conversationId,
        limit: _messagePageSize,
        offset: _messages.length,
      );
      if (!mounted) return;
      final Set<String> existing = _messages
          .map((RemoteChatMessage message) => message.id)
          .toSet();
      setState(() {
        _messages = <RemoteChatMessage>[
          ..._messages,
          ...older.where(
            (RemoteChatMessage message) => existing.add(message.id),
          ),
        ];
        _hasMoreMessages = older.length == _messagePageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _loadOlderError = friendlyErrorMessage(
          error,
          fallback: 'Earlier messages could not be loaded. Please try again.',
        ),
      );
      debugPrint('Could not load older messages: $error');
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _generateReplyPreview() {
    if (_replyingTo == null) return null;
    if (_replyingTo!.kind == 'text') return _replyingTo!.body;

    switch (_replyingTo!.kind) {
      case 'photo':
        return '📷 Photo';
      case 'video':
        return '🎥 Video';
      case 'video_note':
        return '🎥 Video Note';
      case 'audio':
        return '🎵 Audio';
      case 'audio_note':
        return '🎤 Voice Note';
      default:
        return '📎 Attachment';
    }
  }

  Future<void> _sendText([String? preset]) async {
    if (_saving) return;
    final String text = (preset ?? _messageController.text).trim();
    if (text.isEmpty) return;

    setState(() => _saving = true);
    try {
      await _repository.sendText(
        conversationId: widget.conversationId,
        text: text,
        replyText: _generateReplyPreview(),
      );
      if (preset == null) _messageController.clear();
      if (!mounted) return;
      setState(() {
        _replyingTo = null;
        _saving = false;
      });
      await _refreshMessages();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'Your message could not be sent. Please try again.',
        ),
      );
    }
  }

  Future<void> _chooseAttachment() async {
    final String? selection = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF152438),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _attachmentOption(
                context,
                'Take a photo',
                Icons.photo_camera_outlined,
                'camera',
              ),
              _attachmentOption(
                context,
                'Choose a photo',
                Icons.image_outlined,
                'photo',
              ),
              _attachmentOption(
                context,
                'Video clip',
                Icons.movie_outlined,
                'video',
              ),
              _attachmentOption(
                context,
                'Short video note',
                Icons.video_camera_back_outlined,
                'video_note',
              ),
              _attachmentOption(
                context,
                'Audio file',
                Icons.audiotrack,
                'audio',
              ),
            ],
          ),
        ),
      ),
    );
    if (selection == null || !mounted) return;
    switch (selection) {
      case 'camera':
        await _pickImage(ImageSource.camera);
        break;
      case 'photo':
        await _pickImage(ImageSource.gallery);
        break;
      case 'video':
        await _pickVideo(videoNote: false);
        break;
      case 'video_note':
        await _pickVideo(videoNote: true);
        break;
      case 'audio':
        await _pickAudio();
        break;
    }
  }

  Widget _attachmentOption(
    BuildContext sheetContext,
    String label,
    IconData icon,
    String value,
  ) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primaryGreen),
      title: Text(label, style: const TextStyle(color: Colors.white)),
      onTap: () => Navigator.pop(sheetContext, value),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
      );
      if (file == null) return;
      await _sendAttachment(
        kind: 'photo',
        fileName: file.name,
        bytes: await file.readAsBytes(),
      );
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The photo could not be added. Please try again.',
        ),
      );
    }
  }

  Future<void> _pickVideo({required bool videoNote}) async {
    try {
      final XFile? file = await _imagePicker.pickVideo(
        source: videoNote ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
      if (file == null) return;
      await _sendAttachment(
        kind: videoNote ? 'video_note' : 'video',
        fileName: file.name,
        bytes: await file.readAsBytes(),
      );
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The video could not be added. Please try again.',
        ),
      );
    }
  }

  Future<void> _pickAudio() async {
    try {
      // FIXED: Used FilePicker.platform.pickFiles
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        withData: true,
      );
      final PlatformFile? file = result?.files.singleOrNull;
      if (file == null) return;
      final Uint8List? bytes =
          file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) {
        _showMessage('This audio file is not available on the device.');
        return;
      }
      await _sendAttachment(kind: 'audio', fileName: file.name, bytes: bytes);
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The audio file could not be added. Please try again.',
        ),
      );
    }
  }

  Future<void> _sendAttachment({
    required String kind,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _repository.sendAttachment(
        conversationId: widget.conversationId,
        kind: kind,
        fileName: fileName,
        bytes: bytes,
        replyText: _generateReplyPreview(),
      );
      if (!mounted) return;
      setState(() {
        _replyingTo = null;
        _saving = false;
      });
      await _refreshMessages();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The attachment could not be sent. Please try again.',
        ),
      );
    }
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      try {
        final String? path = await _recorder.stop();
        if (!mounted) return;
        setState(() => _recording = false);
        if (path == null) return;
        await _sendAttachment(
          kind: 'audio_note',
          fileName: 'voice_note.m4a',
          bytes: await File(path).readAsBytes(),
        );
      } catch (error) {
        if (mounted) setState(() => _recording = false);
        _showMessage(
          friendlyErrorMessage(
            error,
            fallback: 'The voice note could not be sent. Please try again.',
          ),
        );
      }
      return;
    }

    try {
      if (!await _recorder.hasPermission()) {
        _showMessage(
          'Microphone permission is required to record a voice note.',
        );
        return;
      }
      final Directory directory = await getApplicationDocumentsDirectory();
      final String path =
          '${directory.path}${Platform.pathSeparator}voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (mounted) setState(() => _recording = true);
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback:
              'Recording could not start. Check your microphone and try again.',
        ),
      );
    }
  }

  Future<void> _showMessageActions(RemoteChatMessage message) async {
    final bool mine =
        message.senderUserId == Supabase.instance.client.auth.currentUser?.id;
    final String? action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF152438),
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _attachmentOption(context, 'Reply', Icons.reply, 'reply'),
            _attachmentOption(
              context,
              'React',
              Icons.add_reaction_outlined,
              'react',
            ),
            _attachmentOption(
              context,
              'Forward',
              Icons.forward_outlined,
              'forward',
            ),
            if (mine)
              _attachmentOption(
                context,
                'Delete for everyone',
                Icons.delete_outline,
                'delete',
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'reply':
        setState(() => _replyingTo = message);
        break;
      case 'react':
        await _reactTo(message);
        break;
      case 'forward':
        await _forwardMessage(message);
        break;
      case 'delete':
        await _deleteMessage(message);
        break;
    }
  }

  Future<void> _reactTo(RemoteChatMessage message) async {
    const List<String> reactions = <String>['👍', '💚', '😂', '👏', '🙏'];
    final String? reaction = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF152438),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            children: reactions
                .map(
                  (String emoji) => IconButton(
                    tooltip: emoji,
                    onPressed: () => Navigator.pop(context, emoji),
                    icon: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
    if (reaction == null) return;
    try {
      await _repository.setReaction(message.id, reaction);
      await _refreshMessages();
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The reaction could not be added. Please try again.',
        ),
      );
    }
  }

  Future<void> _forwardMessage(RemoteChatMessage message) async {
    try {
      final List<RemoteChatConversation> conversations = await _repository
          .loadInbox();
      final List<RemoteChatConversation> targets = conversations
          .where(
            (RemoteChatConversation item) =>
                item.id != widget.conversationId && !item.hidden,
          )
          .toList();
      if (!mounted) return;
      if (targets.isEmpty) {
        _showMessage('Start another conversation before forwarding a message.');
        return;
      }
      final RemoteChatConversation? target =
          await showDialog<RemoteChatConversation>(
            context: context,
            builder: (BuildContext context) => SimpleDialog(
              title: const Text('Forward to'),
              children: targets
                  .map(
                    (RemoteChatConversation item) => SimpleDialogOption(
                      onPressed: () => Navigator.pop(context, item),
                      child: Text(item.title),
                    ),
                  )
                  .toList(),
            ),
          );
      if (target == null || !mounted) return;

      if (message.storagePath != null) {
        final Uint8List bytes = await _repository.downloadMedia(
          message.storagePath!,
        );
        await _repository.sendAttachment(
          conversationId: target.id,
          kind: message.kind,
          fileName: message.body,
          bytes: bytes,
        );
      } else {
        await _repository.sendText(
          conversationId: target.id,
          text: 'Forwarded: ${message.body}',
        );
      }
      _showMessage('Message forwarded to ${target.title}.');
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The message could not be forwarded. Please try again.',
        ),
      );
    }
  }

  Future<void> _deleteMessage(RemoteChatMessage message) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text('Delete this message?'),
            content: const Text('It will be removed for both participants.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await _repository.deleteMessage(message.id);
      await _refreshMessages();
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The message could not be deleted. Please try again.',
        ),
      );
    }
  }

  Future<void> _openAttachment(RemoteChatMessage message) async {
    final String? path = message.storagePath;
    if (path == null || path.isEmpty) {
      _showMessage('This attachment is not available.');
      return;
    }
    try {
      final String url = await _repository.signedMediaUrl(path);
      if (message.kind == 'audio' || message.kind == 'audio_note') {
        await _audioPlayer.stop();
        await _audioPlayer.play(UrlSource(url));
        return;
      }
      final bool opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) _showMessage('No app could open this attachment.');
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The attachment could not be opened. Please try again.',
        ),
      );
    }
  }

  Future<void> _editTag() async {
    final RemoteChatConversation? conversation = _conversation;
    if (conversation == null) return;
    final TextEditingController controller = TextEditingController(
      text: conversation.tag ?? '',
    );
    final String? tag = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Conversation label'),
        content: TextField(
          controller: controller,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'e.g. Follow up'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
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
      setState(() {
        _conversation = RemoteChatConversation(
          id: conversation.id,
          productId: conversation.productId,
          title: conversation.title,
          updatedAt: conversation.updatedAt,
          preview: conversation.preview,
          previewKind: conversation.previewKind,
          archived: conversation.archived,
          hidden: conversation.hidden,
          tag: tag.isEmpty ? null : tag,
        );
      });
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback:
              'The conversation label could not be saved. Please try again.',
        ),
      );
    }
  }

  Future<void> _toggleArchive() async {
    final RemoteChatConversation? conversation = _conversation;
    if (conversation == null) return;
    try {
      await _repository.setInboxSettings(
        conversationId: conversation.id,
        archived: !conversation.archived,
      );
      await _loadConversation();
    } catch (error) {
      _showMessage(
        friendlyErrorMessage(
          error,
          fallback: 'The conversation could not be updated. Please try again.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final RemoteChatConversation? conversation = _conversation;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || conversation == null
            ? _buildLoadError()
            : Column(
                children: [
                  _buildHeader(conversation),
                  Expanded(
                    child: _messages.isEmpty
                        ? _buildEmptyMessages()
                        : ScrollEdgeButtons(
                            controller: _scrollController,
                            reverse: true,
                            bottomOffset: 8,
                            child: NotificationListener<ScrollNotification>(
                              onNotification:
                                  (ScrollNotification notification) {
                                    if (notification.metrics.axis ==
                                            Axis.vertical &&
                                        notification.metrics.extentAfter <
                                            250) {
                                      _loadOlderMessages();
                                    }
                                    return false;
                                  },
                              child: ListView.builder(
                                controller: _scrollController,
                                reverse: true,
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  8,
                                  14,
                                  14,
                                ),
                                itemCount:
                                    _messages.length +
                                    (_hasMoreMessages || _loadOlderError != null
                                        ? 1
                                        : 0),
                                itemBuilder: (BuildContext context, int index) {
                                  if (index == _messages.length) {
                                    if (_loadingOlder) {
                                      return const Padding(
                                        padding: EdgeInsets.all(14),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      );
                                    }
                                    return Center(
                                      child: TextButton(
                                        onPressed: _loadOlderMessages,
                                        child: Text(
                                          _loadOlderError == null
                                              ? 'Load older messages'
                                              : 'Retry loading messages',
                                        ),
                                      ),
                                    );
                                  }
                                  return _buildMessage(_messages[index]);
                                },
                              ),
                            ),
                          ),
                  ),
                  if (_saving) const LinearProgressIndicator(minHeight: 2),
                  _buildComposer(),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader(RemoteChatConversation conversation) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to inbox',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, color: Colors.black87),
          ),
          CircleAvatar(
            backgroundColor: AppColors.primaryGreen.withValues(alpha: 0.15),
            child: const Icon(
              Icons.forum_outlined,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conversation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  widget.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: Colors.black54, fontSize: 11),
                ),
                if (conversation.tag != null)
                  Text(
                    conversation.tag!,
                    style: GoogleFonts.inter(
                      color: AppColors.harvestYellow,
                      fontSize: 10,
                    ),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Conversation options',
            onSelected: (String value) {
              if (value == 'tag') _editTag();
              if (value == 'archive') _toggleArchive();
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'tag',
                child: Text('Edit label'),
              ),
              PopupMenuItem<String>(
                value: 'archive',
                child: Text(conversation.archived ? 'Restore' : 'Archive'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMessages() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Start a direct conversation about this listing. Only you and the listing owner can read these messages.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(color: Colors.black54),
        ),
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent),
            const SizedBox(height: 8),
            Text(
              'Could not open this conversation.',
              style: GoogleFonts.poppins(color: Colors.black87),
            ),
            TextButton(
              onPressed: _loadConversation,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage(RemoteChatMessage message) {
    final bool isMine =
        message.senderUserId == Supabase.instance.client.auth.currentUser?.id;
    final Color bubbleColor = isMine ? const Color(0xFFDCF8C6) : Colors.white;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(message),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMine ? 16 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 16),
            ),
            border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.replyText != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.only(left: 8),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: AppColors.primaryGreen, width: 3),
                    ),
                  ),
                  child: Text(
                    message.replyText!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                ),
              if (message.kind == 'text')
                Text(
                  message.body,
                  style: GoogleFonts.inter(color: Colors.black87, fontSize: 14),
                )
              else
                _buildAttachmentMessage(message),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    TimeOfDay.fromDateTime(message.createdAt).format(context),
                    style: GoogleFonts.inter(
                      color: Colors.black45,
                      fontSize: 9,
                    ),
                  ),
                  if (message.reaction != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      message.reaction!,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentMessage(RemoteChatMessage message) {
    if (message.kind == 'photo' && message.storagePath != null) {
      return FutureBuilder<String>(
        future: _signedUrlRequests.putIfAbsent(
          message.storagePath!,
          () => _repository.signedMediaUrl(message.storagePath!),
        ),
        builder: (BuildContext context, AsyncSnapshot<String> snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox(
              width: 180,
              height: 110,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return InkWell(
            onTap: () => _openAttachment(message),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                snapshot.data!,
                width: 200,
                height: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.black45,
                ),
              ),
            ),
          );
        },
      );
    }

    final (IconData icon, String label) = switch (message.kind) {
      'video' => (Icons.play_circle_outline, 'Video clip'),
      'video_note' => (Icons.video_camera_back_outlined, 'Video note'),
      'audio' => (Icons.audiotrack, 'Audio file'),
      'audio_note' => (Icons.mic_none, 'Voice note'),
      _ => (Icons.attach_file, 'Attachment'),
    };
    return InkWell(
      onTap: () => _openAttachment(message),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primaryGreen),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    message.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (message.kind == 'audio' || message.kind == 'audio_note')
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.play_arrow_rounded, color: Colors.black54),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final RemoteChatMessage? replyingTo = _replyingTo;

    return Container(
      padding: EdgeInsets.fromLTRB(
        10,
        8,
        10,
        8 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFF0F0F0),
        border: Border(top: BorderSide(color: Color(0xFFE0E0E0))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyingTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.reply,
                    size: 16,
                    color: AppColors.primaryGreen,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Row(
                      children: [
                        if (replyingTo.kind == 'photo' &&
                            replyingTo.storagePath != null)
                          Container(
                            width: 30,
                            height: 30,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.grey[300],
                            ),
                            child: FutureBuilder<String>(
                              future: _signedUrlRequests.putIfAbsent(
                                replyingTo.storagePath!,
                                () => _repository.signedMediaUrl(
                                  replyingTo.storagePath!,
                                ),
                              ),
                              builder: (context, snapshot) {
                                if (snapshot.hasData) {
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.network(
                                      snapshot.data!,
                                      fit: BoxFit.cover,
                                    ),
                                  );
                                }
                                return const Center(
                                  child: SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        else if (replyingTo.kind != 'text')
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              replyingTo.kind.contains('video')
                                  ? Icons.videocam
                                  : replyingTo.kind.contains('audio')
                                  ? Icons.mic
                                  : Icons.insert_drive_file,
                              size: 18,
                              color: Colors.black54,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            replyingTo.kind == 'text'
                                ? replyingTo.body
                                : (replyingTo.kind == 'photo'
                                      ? 'Photo'
                                      : 'Attachment'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: Colors.black54,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cancel reply',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _replyingTo = null),
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          if (!_saving)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Column(
                children: [
                  _buildQuickReplyRow('Buyer', const <String>[
                    'Is this still available?',
                    'Can you share more details?',
                    'Where can I collect it?',
                    'I am interested.',
                  ]),
                  const SizedBox(height: 4),
                  _buildQuickReplyRow('Seller', const <String>[
                    'Yes, it is still available.',
                    'I can share more details.',
                    'What quantity do you need?',
                    'Let us arrange a safe pickup.',
                  ]),
                ],
              ),
            ),
          Row(
            children: [
              IconButton(
                tooltip: 'Add emoji',
                onPressed: _chooseEmoji,
                icon: const Icon(
                  Icons.emoji_emotions_outlined,
                  color: AppColors.primaryGreen,
                ),
              ),
              IconButton(
                tooltip: 'Attach media',
                onPressed: _saving ? null : _chooseAttachment,
                icon: const Icon(
                  Icons.add_circle_outline,
                  color: AppColors.primaryGreen,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _messageController,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: AppColors.primaryGreen,
                  style: GoogleFonts.inter(color: Colors.black87, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Write a note',
                    hintStyle: GoogleFonts.inter(
                      color: Colors.black45,
                      fontSize: 14,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(color: Color(0xFFDDDDDD)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _sendText(),
                ),
              ),
              IconButton(
                tooltip: _recording ? 'Stop voice note' : 'Record voice note',
                onPressed: _saving ? null : _toggleRecording,
                icon: Icon(
                  _recording ? Icons.stop_circle : Icons.mic_none,
                  color: _recording ? Colors.redAccent : AppColors.primaryGreen,
                ),
              ),
              IconButton(
                tooltip: 'Send note',
                onPressed: _saving ? null : () => _sendText(),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(42, 42),
                ),
                icon: const Icon(Icons.arrow_upward_rounded, size: 21),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickReplyRow(String role, List<String> replies) {
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              role,
              style: GoogleFonts.inter(
                color: Colors.black54,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: replies.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (BuildContext context, int index) {
                final String reply = replies[index];
                return ActionChip(
                  label: Text(reply),
                  onPressed: () => _sendText(reply),
                  labelStyle: GoogleFonts.inter(
                    color: AppColors.primaryGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFDDDDDD)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseEmoji() async {
    const List<String> emojis = <String>[
      '🙂',
      '😊',
      '👍',
      '💚',
      '🌱',
      '🙏',
      '✨',
      '✅',
      '📦',
      '💰',
      '📍',
      '🤝',
    ];
    final String? emoji = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF152438),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: emojis
                .map(
                  (String item) => IconButton(
                    tooltip: item,
                    onPressed: () => Navigator.pop(context, item),
                    icon: Text(item, style: const TextStyle(fontSize: 25)),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
    if (emoji == null || !mounted) return;
    final TextEditingValue value = _messageController.value;
    final int start = value.selection.start < 0
        ? value.text.length
        : value.selection.start;
    final int end = value.selection.end < 0 ? start : value.selection.end;
    _messageController.value = value.copyWith(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }
}

extension<T> on List<T> {
  T? get singleOrNull => length == 1 ? single : null;
}
