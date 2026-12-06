enum GameStatus { waiting, playing, finished }

enum PlayerSymbol { x, o }

class GameModel {
  final String id;
  final String playerXId;
  final String playerXName;
  final String? playerOId;
  final String playerOName;
  final List<String> board; // 9 kotak, isi: '', 'X', 'O'
  final PlayerSymbol currentTurn;
  final GameStatus status;
  final String? winnerId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const GameModel({
    required this.id,
    required this.playerXId,
    this.playerXName = '',
    this.playerOId,
    this.playerOName = '',
    required this.board,
    required this.currentTurn,
    required this.status,
    this.winnerId,
    required this.createdAt,
    this.updatedAt,
  });

  factory GameModel.fromMap(Map<String, dynamic> map, String id) {
    final rawBoard = List<String>.from(map['board'] ?? const []);
    // Papan harus selalu 9 kotak
    final board = rawBoard.length == 9 ? rawBoard : List<String>.filled(9, '');
    return GameModel(
      id: id,
      playerXId: (map['playerXId'] ?? '') as String,
      playerXName: (map['playerXName'] ?? '') as String,
      playerOId: map['playerOId'] as String?,
      playerOName: (map['playerOName'] ?? '') as String,
      board: board,
      currentTurn: map['currentTurn'] == 'O' ? PlayerSymbol.o : PlayerSymbol.x,
      status: GameStatus.values.firstWhere(
        (e) => e.name == (map['status'] ?? 'waiting'),
        orElse: () => GameStatus.waiting,
      ),
      winnerId: map['winnerId'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['createdAt'] ?? 0) as num).toInt()),
      updatedAt: map['updatedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch((map['updatedAt'] as num).toInt())
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'playerXId': playerXId,
      'playerXName': playerXName,
      'playerOId': playerOId,
      'playerOName': playerOName,
      'players': [playerXId, if (playerOId != null) playerOId],
      'board': board,
      'currentTurn': currentTurn == PlayerSymbol.o ? 'O' : 'X',
      'status': status.name,
      'winnerId': winnerId,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt?.millisecondsSinceEpoch,
    };
  }

  bool get isDraw =>
      status == GameStatus.finished &&
      winnerId == null &&
      board.every((c) => c.isNotEmpty);
  bool get isFinished => status == GameStatus.finished;

  /// Simbol milik [uid], atau null jika bukan pemain di game ini.
  PlayerSymbol? symbolOf(String uid) {
    if (uid == playerXId) return PlayerSymbol.x;
    if (playerOId != null && uid == playerOId) return PlayerSymbol.o;
    return null;
  }

  String? opponentOf(String uid) {
    if (uid == playerXId) return playerOId;
    if (playerOId != null && uid == playerOId) return playerXId;
    return null;
  }

  String? get currentTurnPlayerId =>
      currentTurn == PlayerSymbol.x ? playerXId : playerOId;

  bool isMyTurn(String uid) =>
      status == GameStatus.playing && currentTurnPlayerId == uid;

  GameModel copyWith({
    String? playerOId,
    String? playerOName,
    List<String>? board,
    PlayerSymbol? currentTurn,
    GameStatus? status,
    String? winnerId,
    DateTime? updatedAt,
  }) {
    return GameModel(
      id: id,
      playerXId: playerXId,
      playerXName: playerXName,
      playerOId: playerOId ?? this.playerOId,
      playerOName: playerOName ?? this.playerOName,
      board: board ?? this.board,
      currentTurn: currentTurn ?? this.currentTurn,
      status: status ?? this.status,
      winnerId: winnerId ?? this.winnerId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
