import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/chat_model.dart';
import '../models/group_model.dart';
import '../services/chat_service.dart';
import '../services/group_service.dart';

/// Menyimpan daftar chat 1v1 dan grup milik user yang sedang login.
/// Dipanggil start() saat HomeScreen dibuka dan stop() saat ditutup.
class ChatProvider extends ChangeNotifier {
  final ChatService _chatService = ChatService();
  final GroupService _groupService = GroupService();

  String? _uid;
  List<ChatModel> chats = [];
  List<GroupModel> groups = [];
  bool chatsLoaded = false;
  bool groupsLoaded = false;

  StreamSubscription<List<ChatModel>>? _chatSub;
  StreamSubscription<List<GroupModel>>? _groupSub;

  void start(String uid) {
    if (_uid == uid) return;
    _cancel();
    _uid = uid;
    chats = [];
    groups = [];
    chatsLoaded = false;
    groupsLoaded = false;

    _chatSub = _chatService.chatsStream(uid).listen((list) {
      chats = list;
      chatsLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('chatsStream error: $e');
      chatsLoaded = true;
      notifyListeners();
    });

    _groupSub = _groupService.groupsStream(uid).listen((list) {
      groups = list;
      groupsLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('groupsStream error: $e');
      groupsLoaded = true;
      notifyListeners();
    });
  }

  void stop() {
    _cancel();
    _uid = null;
    chats = [];
    groups = [];
    chatsLoaded = false;
    groupsLoaded = false;
  }

  void _cancel() {
    _chatSub?.cancel();
    _groupSub?.cancel();
    _chatSub = null;
    _groupSub = null;
  }

  /// UID semua orang yang pernah chat dengan saya (dipakai untuk status & picker).
  Set<String> get partnerIds {
    final uid = _uid;
    if (uid == null) return {};
    return chats
        .map((c) => c.otherUid(uid))
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  int get totalUnread {
    final uid = _uid;
    if (uid == null) return 0;
    var total = 0;
    for (final c in chats) {
      total += c.unreadFor(uid);
    }
    return total;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }
}
