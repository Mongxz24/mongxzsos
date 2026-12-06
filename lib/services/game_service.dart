import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/game_model.dart';
import '../models/user_model.dart';

class GameException implements Exception {
  final String message;
  const GameException(this.message);
  @override
  String toString() => message;
}

class GameService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _games =>
      _db.collection('games');

  static const List<List<int>> _lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  /// Kembalikan 3 index kotak pemenang, atau null kalau belum ada pemenang.
  static List<int>? winningLine(List<String> board) {
    if (board.length != 9) return null;
    for (final line in _lines) {
      final a = board[line[0]];
      if (a.isNotEmpty && a == board[line[1]] && a == board[line[2]]) {
        return line;
      }
    }
    return null;
  }

  // ------------------------------------------------------------ STREAM

  Stream<GameModel?> gameStream(String gameId) {
    return _games.doc(gameId).snapshots().map((s) {
      final data = s.data();
      if (!s.exists || data == null) return null;
      return GameModel.fromMap(data, s.id);
    });
  }

  /// Room terbuka (menunggu lawan), maksimal umur 30 menit.
  Stream<List<GameModel>> openRooms() {
    return _games
        .where('status', isEqualTo: 'waiting')
        .limit(50)
        .snapshots()
        .map((s) {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 30));
      final list = s.docs
          .map((d) => GameModel.fromMap(d.data(), d.id))
          .where((g) => g.createdAt.isAfter(cutoff))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Game milik saya yang belum selesai (menunggu / sedang main).
  Stream<List<GameModel>> myActiveGames(String uid) {
    return _games
        .where('players', arrayContains: uid)
        .limit(50)
        .snapshots()
        .map((s) {
      final list = s.docs
          .map((d) => GameModel.fromMap(d.data(), d.id))
          .where((g) => g.status != GameStatus.finished)
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // ------------------------------------------------------------ AKSI

  Future<String> createGame(UserModel user) async {
    final ref = _games.doc();
    final game = GameModel(
      id: ref.id,
      playerXId: user.uid,
      playerXName: user.name,
      board: List<String>.filled(9, ''),
      currentTurn: PlayerSymbol.x,
      status: GameStatus.waiting,
      createdAt: DateTime.now(),
    );
    await ref.set(game.toMap());
    return ref.id;
  }

  Future<void> joinGame(String gameId, UserModel user) async {
    final ref = _games.doc(gameId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw const GameException('Room tidak ditemukan');
      }
      final game = GameModel.fromMap(data, snap.id);
      if (game.playerXId == user.uid) {
        return; // pemilik room, tidak perlu join
      }
      if (game.status != GameStatus.waiting || game.playerOId != null) {
        throw const GameException('Room sudah penuh atau sudah dimulai');
      }
      tx.update(ref, {
        'playerOId': user.uid,
        'playerOName': user.name,
        'players': [game.playerXId, user.uid],
        'status': GameStatus.playing.name,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<void> makeMove(String gameId, String uid, int index) async {
    final ref = _games.doc(gameId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw const GameException('Game tidak ditemukan');
      }
      final game = GameModel.fromMap(data, snap.id);

      if (game.status != GameStatus.playing) {
        throw const GameException('Game belum dimulai atau sudah selesai');
      }
      final symbol = game.symbolOf(uid);
      if (symbol == null) {
        throw const GameException('Kamu bukan pemain di game ini');
      }
      if (game.currentTurn != symbol) {
        throw const GameException('Bukan giliranmu');
      }
      if (index < 0 || index > 8) {
        throw const GameException('Kotak tidak valid');
      }
      if (game.board[index].isNotEmpty) {
        throw const GameException('Kotak sudah terisi');
      }

      final board = List<String>.from(game.board);
      board[index] = symbol == PlayerSymbol.x ? 'X' : 'O';

      GameStatus status = GameStatus.playing;
      String? winnerId;
      if (winningLine(board) != null) {
        status = GameStatus.finished;
        winnerId = uid;
      } else if (board.every((c) => c.isNotEmpty)) {
        status = GameStatus.finished; // seri
      }

      final next =
          symbol == PlayerSymbol.x ? PlayerSymbol.o : PlayerSymbol.x;
      tx.update(ref, {
        'board': board,
        'currentTurn': next == PlayerSymbol.x ? 'X' : 'O',
        'status': status.name,
        'winnerId': winnerId,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  /// Menyerah: lawan otomatis menang.
  Future<void> resign(String gameId, String uid) async {
    final ref = _games.doc(gameId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (!snap.exists || data == null) return;
      final game = GameModel.fromMap(data, snap.id);
      if (game.status != GameStatus.playing) return;
      final opponent = game.opponentOf(uid);
      if (opponent == null) return;
      tx.update(ref, {
        'status': GameStatus.finished.name,
        'winnerId': opponent,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  /// Batalkan room yang masih menunggu lawan (hanya pemilik).
  Future<void> cancelRoom(String gameId, String uid) async {
    final ref = _games.doc(gameId);
    final snap = await ref.get();
    final data = snap.data();
    if (!snap.exists || data == null) return;
    final game = GameModel.fromMap(data, snap.id);
    if (game.playerXId == uid && game.status == GameStatus.waiting) {
      await ref.delete();
    }
  }
}
