import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/navigation_provider.dart';
import '../chats/chats_screen.dart';
import '../market/market_screen.dart';
import '../post/post_screen.dart';
import '../profile/profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const List<Widget> _tabs = <Widget>[
    MarketScreen(),
    PostScreen(),
    ChatsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final int selectedTab = context.watch<NavigationProvider>().selectedTab;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IndexedStack(index: selectedTab, children: _tabs),
    );
  }
}
