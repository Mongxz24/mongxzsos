import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/phone_lookup_dialog.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/chat_model.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import 'chat_detail_screen.dart';
import 'create_group_screen.dart';
import 'group_chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  Future<void> _newChat(BuildContext context, String myUid) async {
    final user = await showPhoneLookupDialog(context, myUid: myUid);
    if (user == null || !context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatDetailScreen(otherUser: user)),
    );
  }

  void _showNewMenu(BuildContext context, String myUid) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_rounded,
                  color: AppColors.primaryDark),
              title: const Text('Chat baru (cari nomor WA)'),
              onTap: () {
                Navigator.pop(sheetContext);
                _newChat(context, myUid);
              },
            ),
            ListTile(
              leading: const Icon(Icons.groups_rounded,
                  color: AppColors.primaryDark),
              title: const Text('Grup baru'),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChatProvider>();
    final myUid = context.read<AuthProvider>().firebaseUser!.uid;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            const TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              tabs: [Tab(text: 'Chat'), Tab(text: 'Grup')],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _ChatsTab(
                    chats: provider.chats,
                    loaded: provider.chatsLoaded,
                    myUid: myUid,
                  ),
                  _GroupsTab(
                    groups: provider.groups,
                    loaded: provider.groupsLoaded,
                    myUid: myUid,
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: () => _showNewMenu(context, myUid),
          child: const Icon(Icons.add_comment_rounded),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _Empty({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: AppColors.primary),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(
                  fontSize: 16, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- CHAT 1v1

class _ChatsTab extends StatelessWidget {
  final List<ChatModel> chats;
  final bool loaded;
  final String myUid;
  const _ChatsTab({required this.chats, required this.loaded, required this.myUid});

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (chats.isEmpty) {
      return const _Empty(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Belum ada chat',
        subtitle: 'Tekan tombol + lalu cari teman lewat nomor WA',
      );
    }
    return ListView.builder(
      itemCount: chats.length,
      itemBuilder: (context, i) => _ChatTile(
        key: ValueKey(chats[i].id),
        chat: chats[i],
        myUid: myUid,
      ),
    );
  }
}

class _ChatTile extends StatefulWidget {
  final ChatModel chat;
  final String myUid;
  const _ChatTile({super.key, required this.chat, required this.myUid});

  @override
  State<_ChatTile> createState() => _ChatTileState();
}

class _ChatTileState extends State<_ChatTile> {
  late final Stream<UserModel?> _userStream;

  @override
  void initState() {
    super.initState();
    final otherUid = widget.chat.otherUid(widget.myUid);
    _userStream = context.read<AuthProvider>().service.userStream(otherUid);
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final unread = chat.unreadFor(widget.myUid);

    return StreamBuilder<UserModel?>(
      stream: _userStream,
      builder: (context, snap) {
        final user = snap.data;
        final name = user?.name ?? '...';
        return ListTile(
          leading: UserAvatar(photoUrl: user?.photoUrl, name: name, radius: 26),
          title: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(chat.lastMessage,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatChatTime(chat.lastMessageAt),
                style: TextStyle(
                  fontSize: 12,
                  color: unread > 0 ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              if (unread > 0)
                CircleAvatar(
                  radius: 10,
                  backgroundColor: AppColors.primary,
                  child: Text('$unread',
                      style: const TextStyle(fontSize: 11, color: Colors.white)),
                ),
            ],
          ),
          onTap: user == null
              ? null
              : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatDetailScreen(otherUser: user),
                    ),
                  ),
        );
      },
    );
  }
}

// -------------------------------------------------------------------- GRUP

class _GroupsTab extends StatelessWidget {
  final List<GroupModel> groups;
  final bool loaded;
  final String myUid;
  const _GroupsTab({required this.groups, required this.loaded, required this.myUid});

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (groups.isEmpty) {
      return const _Empty(
        icon: Icons.groups_outlined,
        title: 'Belum ada grup',
        subtitle: 'Tekan tombol + lalu pilih "Grup baru"',
      );
    }
    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final g = groups[i];
        return ListTile(
          key: ValueKey(g.id),
          leading: UserAvatar(
            photoUrl: g.photoUrl,
            name: g.name,
            radius: 26,
            fallbackIcon: Icons.groups_rounded,
          ),
          title: Text(g.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(g.lastMessage,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(
            formatChatTime(g.lastMessageAt),
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => GroupChatScreen(groupId: g.id)),
          ),
        );
      },
    );
  }
}
