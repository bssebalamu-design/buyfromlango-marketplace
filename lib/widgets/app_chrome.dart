import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_model.dart';
import '../models/remote_chat_model.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/market_provider.dart';
import '../providers/navigation_provider.dart';
import '../services/listing_comment_repository.dart';
import '../utils/constants.dart';
import '../screens/auth/sign_in_screen.dart';
import '../screens/offline/offline_screen.dart';
import '../screens/chats/chat_detail_screen.dart';
import '../screens/bulk_demands_screen.dart';
import '../screens/market/market_insights_screen.dart';
import '../services/remote_chat_repository.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class AppChrome extends StatefulWidget {
  const AppChrome({super.key, required this.child});

  final Widget child;

  @override
  State<AppChrome> createState() => _AppChromeState();
}

class _AppChromeState extends State<AppChrome> {
  final RemoteChatRepository _chatRepository = RemoteChatRepository();
  final ListingCommentRepository _commentRepository =
      ListingCommentRepository();
  RealtimeChannel? _chatChannel;
  RealtimeChannel? _activityChannel;
  String? _notificationUserId;
  List<RemoteChatConversation> _conversations = <RemoteChatConversation>[];
  Map<String, int> _commentCounts = <String, int>{};
  Map<String, int> _seenViews = <String, int>{};
  Map<String, int> _seenComments = <String, int>{};
  String _listingSignature = '';
  String? _notificationError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? userId = context.watch<AuthProvider>().user?.id;
    final List<ProductModel> listings = _ownedListings();
    final String signature = listings
        .map((ProductModel item) => '${item.id}:${item.viewCount}')
        .join('|');
    if (userId != _notificationUserId) {
      _notificationUserId = userId;
      _listingSignature = signature;
      _commentCounts = <String, int>{};
      _seenViews = <String, int>{};
      _seenComments = <String, int>{};
      if (_chatChannel != null) {
        unawaited(_chatRepository.removeChannel(_chatChannel!));
        _chatChannel = null;
      }
      if (_activityChannel != null) {
        unawaited(Supabase.instance.client.removeChannel(_activityChannel!));
        _activityChannel = null;
      }
      if (userId != null) {
        unawaited(_loadNotifications());
        unawaited(_subscribeToNotifications());
        unawaited(_subscribeToListingActivity());
        unawaited(_refreshListingActivity(listings));
      } else {
        setState(() {
          _conversations = <RemoteChatConversation>[];
          _commentCounts = <String, int>{};
        });
      }
    } else if (userId != null && signature != _listingSignature) {
      _listingSignature = signature;
      unawaited(_refreshListingActivity(listings));
    }
  }

  @override
  void dispose() {
    final RealtimeChannel? channel = _chatChannel;
    if (channel != null) unawaited(_chatRepository.removeChannel(channel));
    final RealtimeChannel? activityChannel = _activityChannel;
    if (activityChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(activityChannel));
    }
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    try {
      final List<RemoteChatConversation> conversations = await _chatRepository
          .loadInbox();
      if (!mounted) return;
      setState(() => _conversations = conversations);
    } catch (_) {
      if (!mounted) return;
      setState(() => _conversations = <RemoteChatConversation>[]);
    }
  }

  Future<void> _subscribeToNotifications() async {
    final String? userId = _notificationUserId;
    if (userId == null) return;
    try {
      final RealtimeChannel channel = await _chatRepository.watchInbox(() {
        if (mounted && userId == _notificationUserId) {
          unawaited(_loadNotifications());
        }
      });
      if (!mounted || userId != _notificationUserId) {
        await _chatRepository.removeChannel(channel);
        return;
      }
      _chatChannel = channel;
    } catch (_) {}
  }

  static const List<String> _titles = <String>[
    'Market',
    'Post',
    'Chats',
    'Profile',
  ];

  void _goToHome(BuildContext context, {int tab = 0}) {
    appNavigatorKey.currentState?.popUntil(
      (Route<dynamic> route) => route.isFirst,
    );
    context.read<NavigationProvider>().selectTab(tab);
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final ConnectivityProvider connectivity = context
        .watch<ConnectivityProvider>();
    context.watch<MarketProvider>();
    final int selectedTab = context.watch<NavigationProvider>().selectedTab;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Column(
          children: [
            _buildTopRibbon(context, auth, selectedTab),
            if (connectivity.showReconnectedNotice)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'You’re back online',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    ignoring: connectivity.hasInternet == false,
                    child: Offstage(
                      offstage: connectivity.hasInternet == false,
                      child: widget.child,
                    ),
                  ),
                  if (connectivity.hasInternet == false)
                    OfflineScreen(onRetry: connectivity.checkNow),
                ],
              ),
            ),
            _buildBottomRibbon(context, selectedTab),
          ],
        ),
      ),
    );
  }

  Widget _buildTopRibbon(
    BuildContext context,
    AuthProvider auth,
    int selectedTab,
  ) {
    final int notificationCount = _notificationCount(auth.user?.id);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x24004D20),
            blurRadius: 18,
            spreadRadius: -3,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.darkGreen.withValues(alpha: 0.95),
                  AppColors.deepForestGreen.withValues(alpha: 0.92),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x66FFFFFF), width: 1.1),
            ),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _goToHome(context),
                  child: Image.asset(
                    'assets/branding/buy_from_lango_logo.png',
                    width: 42,
                    height: 42,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 10),
                
                // FIXED: Wrapped in Expanded to prevent horizontal overflow
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Buy From Lango',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _titles[selectedTab],
                        style: GoogleFonts.inter(
                          color: AppColors.harvestYellow,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                
                Semantics(
                  label: 'Market insights',
                  button: true,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => appNavigatorKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MarketInsightsScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.show_chart_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                Semantics(
                  label: 'Bulk buyers',
                  button: true,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => appNavigatorKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BulkDemandsScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.shopping_basket_outlined,
                      color: Colors.white,
                    ),
                  ),
                ),
                Semantics(
                  label: notificationCount == 0
                      ? 'Notifications'
                      : '$notificationCount notifications',
                  button: true,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _openNotificationsPanel,
                        icon: const Icon(
                          Icons.notifications_none_rounded,
                          color: Colors.white,
                        ),
                      ),
                      if (notificationCount > 0)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: const BoxDecoration(
                              color: AppColors.harvestYellow,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _formatCount(notificationCount),
                              style: GoogleFonts.inter(
                                color: AppColors.deepForestGreen,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Semantics(
                  label: auth.isSignedIn ? 'Profile' : 'Sign in',
                  button: true,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      if (auth.isSignedIn) {
                        _goToHome(context, tab: 3);
                      } else {
                        appNavigatorKey.currentState?.push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SignInScreen(),
                          ),
                        );
                      }
                    },
                    icon: Icon(
                      auth.isSignedIn ? Icons.account_circle : Icons.login,
                      color: AppColors.harvestYellow,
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

  Future<void> _openNotificationsPanel() async {
    await _loadNotifications();
    if (!mounted) return;
    final BuildContext? navigatorContext =
        appNavigatorKey.currentState?.overlay?.context;
    if (navigatorContext == null) {
      debugPrint('Could not open notifications: app navigator is unavailable.');
      return;
    }
    final MarketProvider market = context.read<MarketProvider>();
    await market.fetchProducts();
    final List<ProductModel> listings = _ownedListings();
    await _refreshListingActivity(listings);
    if (!mounted || !navigatorContext.mounted) return;
    final Map<String, int> commentsAtOpen = Map<String, int>.of(_commentCounts);
    final Map<String, int> newViews = <String, int>{
      for (final ProductModel item in listings)
        item.id: _positiveDelta(item.viewCount, _seenViews[item.id]),
    };
    final Map<String, int> newComments = <String, int>{
      for (final ProductModel item in listings)
        item.id: _positiveDelta(
          commentsAtOpen[item.id] ?? 0,
          _seenComments[item.id],
        ),
    };

    await showModalBottomSheet<void>(
      context: navigatorContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        final List<RemoteChatConversation> unread = _conversations
            .where((RemoteChatConversation conversation) => conversation.unread)
            .toList();
        final List<RemoteChatConversation> recent = _conversations
            .where(
              (RemoteChatConversation conversation) => !conversation.hidden,
            )
            .take(8)
            .toList();
        final List<ProductModel> activeListings = listings.toList()
          ..sort((ProductModel a, ProductModel b) {
            final int activityA = a.viewCount + (commentsAtOpen[a.id] ?? 0);
            final int activityB = b.viewCount + (commentsAtOpen[b.id] ?? 0);
            return activityB.compareTo(activityA);
          });

        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.68,
            ),
            decoration: BoxDecoration(
              color: AppColors.deepForestGreen.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x4D000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.notifications_active_outlined,
                            color: AppColors.harvestYellow,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Notifications',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (unread.isNotEmpty ||
                        _newViewCount(listings) > 0 ||
                        _newCommentCount(listings) > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                        child: Text(
                          [
                            if (unread.isNotEmpty)
                              '${unread.length} unread chat${unread.length == 1 ? '' : 's'}',
                            if (_newViewCount(listings) > 0)
                              '${_newViewCount(listings)} new listing view${_newViewCount(listings) == 1 ? '' : 's'}',
                            if (_newCommentCount(listings) > 0)
                              '${_newCommentCount(listings)} unread comment${_newCommentCount(listings) == 1 ? '' : 's'}',
                          ].join(' · '),
                          style: GoogleFonts.inter(
                            color: AppColors.harvestYellow,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (_notificationError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                        child: Text(
                          _notificationError!,
                          style: GoogleFonts.inter(
                            color: AppColors.harvestYellow,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    Flexible(
                      child: recent.isEmpty && activeListings.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  'No new notifications',
                                  style: GoogleFonts.inter(
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                              children: [
                                if (activeListings.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      6,
                                      0,
                                      6,
                                      6,
                                    ),
                                    child: Text(
                                      'Your listing activity',
                                      style: GoogleFonts.inter(
                                        color: AppColors.harvestYellow,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  for (final ProductModel item
                                      in activeListings)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: ListTile(
                                        dense: true,
                                        tileColor: Colors.white.withValues(
                                          alpha: 0.07,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        leading: const Icon(
                                          Icons.inventory_2_outlined,
                                          color: AppColors.harvestYellow,
                                        ),
                                        title: Text(
                                          item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${item.viewCount} views · ${newViews[item.id] ?? 0} new · ${newComments[item.id] ?? 0} unread comments',
                                          style: GoogleFonts.inter(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                                if (recent.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      6,
                                      6,
                                      6,
                                      6,
                                    ),
                                    child: Text(
                                      'Chats',
                                      style: GoogleFonts.inter(
                                        color: AppColors.harvestYellow,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                for (final RemoteChatConversation conversation
                                    in recent)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: ListTile(
                                      tileColor: Colors.white.withValues(
                                        alpha: conversation.unread
                                            ? 0.12
                                            : 0.06,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: BorderSide(
                                          color: conversation.unread
                                              ? AppColors.harvestYellow
                                                    .withValues(alpha: 0.55)
                                              : Colors.white10,
                                        ),
                                      ),
                                      leading: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: AppColors.harvestYellow
                                              .withValues(alpha: 0.16),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.chat_bubble_outline,
                                          color: AppColors.harvestYellow,
                                        ),
                                      ),
                                      title: Text(
                                        conversation.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontWeight: conversation.unread
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        conversation.preview.isEmpty
                                            ? 'New listing conversation'
                                            : conversation.preview,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: conversation.unread
                                          ? Container(
                                              width: 10,
                                              height: 10,
                                              decoration: const BoxDecoration(
                                                color: AppColors.harvestYellow,
                                                shape: BoxShape.circle,
                                              ),
                                            )
                                          : null,
                                      onTap: () async {
                                        await _chatRepository
                                            .markConversationRead(
                                              conversation.id,
                                            );
                                        if (!sheetContext.mounted) return;
                                        Navigator.pop(sheetContext);
                                        if (!mounted) return;
                                        appNavigatorKey.currentState?.push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => ChatDetailScreen(
                                              conversationId: conversation.id,
                                              title: conversation.title,
                                              subtitle:
                                                  'Private listing conversation',
                                            ),
                                          ),
                                        );
                                        await _loadNotifications();
                                      },
                                    ),
                                  ),
                              ],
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
    if (mounted) {
      await _markListingActivityRead(listings, commentsAtOpen);
    }
  }

  List<ProductModel> _ownedListings() {
    final String? userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return <ProductModel>[];
    return context
        .read<MarketProvider>()
        .allProducts
        .where(
          (ProductModel item) =>
              item.userId == userId || item.farmerId == userId,
        )
        .toList();
  }

  Future<void> _subscribeToListingActivity() async {
    final String? userId = _notificationUserId;
    if (userId == null) return;
    final RealtimeChannel channel = Supabase.instance.client
        .channel('listing-notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'product_comments',
          callback: (_) => unawaited(_refreshListingActivity(_ownedListings())),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'products',
          callback: (_) async {
            if (!mounted || userId != _notificationUserId) return;
            await context.read<MarketProvider>().fetchProducts();
            if (mounted && userId == _notificationUserId) {
              await _refreshListingActivity(_ownedListings());
            }
          },
        )
        .subscribe();
    if (!mounted || userId != _notificationUserId) {
      await Supabase.instance.client.removeChannel(channel);
      return;
    }
    _activityChannel = channel;
  }

  Future<void> _refreshListingActivity(List<ProductModel> listings) async {
    final String? userId = _notificationUserId;
    if (userId == null || listings.isEmpty) return;
    try {
      final Map<String, int> commentCounts = await _commentRepository
          .loadTopLevelCounts(listings.map((ProductModel item) => item.id));
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      final Map<String, int> seenViews = Map<String, int>.of(_seenViews);
      final Map<String, int> seenComments = Map<String, int>.of(_seenComments);
      for (final ProductModel item in listings) {
        final String viewKey = _viewKey(userId, item.id);
        final String commentKey = _commentKey(userId, item.id);
        seenViews[item.id] = preferences.getInt(viewKey) ?? item.viewCount;
        seenComments[item.id] =
            preferences.getInt(commentKey) ?? (commentCounts[item.id] ?? 0);
        if (!preferences.containsKey(viewKey)) {
          await preferences.setInt(viewKey, item.viewCount);
        }
        if (!preferences.containsKey(commentKey)) {
          await preferences.setInt(commentKey, commentCounts[item.id] ?? 0);
        }
      }
      if (!mounted || userId != _notificationUserId) return;
      setState(() {
        _commentCounts = commentCounts;
        _seenViews = seenViews;
        _seenComments = seenComments;
        _notificationError = null;
      });
    } catch (error) {
      debugPrint('Could not load listing notifications: $error');
      if (!mounted) return;
      setState(() => _notificationError = 'Listing activity is unavailable.');
    }
  }

  Future<void> _markListingActivityRead(
    List<ProductModel> listings,
    Map<String, int> commentsAtOpen,
  ) async {
    final String? userId = _notificationUserId;
    if (userId == null) return;
    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      for (final ProductModel item in listings) {
        final int comments = commentsAtOpen[item.id] ?? 0;
        await preferences.setInt(_viewKey(userId, item.id), item.viewCount);
        await preferences.setInt(_commentKey(userId, item.id), comments);
      }
    } catch (error) {
      debugPrint('Could not save notification read state: $error');
      if (mounted) {
        setState(
          () => _notificationError = 'Could not save notification read state.',
        );
      }
      return;
    }
    if (!mounted || userId != _notificationUserId) return;
    setState(() {
      _seenViews = <String, int>{
        for (final ProductModel item in listings) item.id: item.viewCount,
      };
      _seenComments = <String, int>{
        for (final ProductModel item in listings)
          item.id: commentsAtOpen[item.id] ?? 0,
      };
    });
  }

  String _viewKey(String userId, String productId) =>
      'market-notifications-$userId-views-$productId';

  String _commentKey(String userId, String productId) =>
      'market-notifications-$userId-comments-$productId';

  int _notificationCount(String? userId) {
    final int unreadChats = userId == null
        ? 0
        : _conversations
              .where((RemoteChatConversation item) => item.unread)
              .length;
    final List<ProductModel> listings = _ownedListings();
    return unreadChats + _newViewCount(listings) + _newCommentCount(listings);
  }

  int _newViewCount(List<ProductModel> listings) => listings.fold<int>(
    0,
    (int total, ProductModel item) =>
        total + _positiveDelta(item.viewCount, _seenViews[item.id]),
  );

  int _newCommentCount(List<ProductModel> listings) => listings.fold<int>(
    0,
    (int total, ProductModel item) =>
        total +
        _positiveDelta(_commentCounts[item.id] ?? 0, _seenComments[item.id]),
  );

  int _positiveDelta(int current, int? previous) {
    if (previous == null || current <= previous) return 0;
    return current - previous;
  }

  String _formatCount(int count) => count > 99 ? '99+' : '$count';

  Widget _buildBottomRibbon(BuildContext context, int selectedTab) {
    const List<String> labels = <String>['Market', 'Post', 'Chats', 'Profile'];
    const List<IconData> icons = <IconData>[
      Icons.storefront_outlined,
      Icons.add_box_outlined,
      Icons.chat_bubble_outline,
      Icons.person_outline,
    ];
    const List<IconData> activeIcons = <IconData>[
      Icons.storefront,
      Icons.add_box,
      Icons.chat_bubble,
      Icons.person,
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: const BoxDecoration(
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x24004D20),
            blurRadius: 18,
            spreadRadius: -3,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[AppColors.darkGreen, AppColors.deepForestGreen],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0x66FFFFFF), width: 1.1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _RibbonItem(
                    label: 'Back',
                    icon: Icons.arrow_back,
                    selected: false,
                    onTap: () {
                      final NavigatorState? navigator =
                          appNavigatorKey.currentState;
                      if (navigator == null) return;
                      if (navigator.canPop()) {
                        navigator.pop();
                      } else {
                        _goToHome(context);
                      }
                    },
                  ),
                ),
                for (int index = 0; index < labels.length; index++)
                  Expanded(
                    child: _RibbonItem(
                      label: labels[index],
                      icon: selectedTab == index
                          ? activeIcons[index]
                          : icons[index],
                      selected: selectedTab == index,
                      onTap: () => _goToHome(context, tab: index),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RibbonItem extends StatelessWidget {
  const _RibbonItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? AppColors.harvestYellow : Colors.white70;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withValues(alpha: 0.08) : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                color: color,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}