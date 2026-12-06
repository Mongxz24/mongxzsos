import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../chat/chat_list_screen.dart';
import '../game/xox_screen.dart';
import '../profile/profile_screen.dart';
import '../status/status_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  late final AuthProvider _auth;
  late final ChatProvider _chat;

  static const List<String> _titles = ['Mongxzsos', 'Status', 'Game', 'Profil'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = context.read<AuthProvider>();
    _chat = context.read<ChatProvider>();

    final uid = _auth.firebaseUser!.uid;
    _chat.start(uid);
    _auth.service.setOnline(uid, true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final uid = _auth.firebaseUser?.uid;
    if (uid == null) return;
    _auth.service.setOnline(uid, state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chat.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<ChatProvider>().totalUnread;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(_titles[_currentIndex])),
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          ChatListScreen(),
          StatusListScreen(),
          _GamesTab(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        items: [
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
            activeIcon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.chat_bubble_rounded),
            ),
            label: 'Chat',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.circle_outlined),
            activeIcon: Icon(Icons.circle_rounded),
            label: 'Status',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.games_outlined),
            activeIcon: Icon(Icons.games_rounded),
            label: 'Game',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

/// Daftar game. Sekarang baru XOX; game lain tinggal ditambah di sini.
class _GamesTab extends StatelessWidget {
  const _GamesTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: AppColors.primaryLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            leading: const CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.grid_3x3_rounded, color: Colors.white),
            ),
            title: const Text('XOX (Tic Tac Toe)',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Main bareng teman secara online'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const XoxScreen()),
            ),
          ),
        ),
      ],
    );
  }
}
