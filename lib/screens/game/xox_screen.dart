import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/custom_button.dart';
import '../../models/game_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/game_service.dart';

// =====================================================================
// LOBI XOX: buat room, gabung room, lanjutkan game yang belum selesai
// =====================================================================

class XoxScreen extends StatefulWidget {
  const XoxScreen({super.key});

  @override
  State<XoxScreen> createState() => _XoxScreenState();
}

class _XoxScreenState extends State<XoxScreen> {
  final GameService _service = GameService();
  late final String _myUid;
  late final Stream<List<GameModel>> _openRooms;
  late final Stream<List<GameModel>> _myGames;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _myUid = context.read<AuthProvider>().firebaseUser!.uid;
    _openRooms = _service.openRooms();
    _myGames = _service.myActiveGames(_myUid);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openBoard(String gameId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => XoxBoardScreen(gameId: gameId)),
    );
  }

  Future<void> _createRoom() async {
    final me = context.read<AuthProvider>().profile;
    if (me == null || _busy) return;
    setState(() => _busy = true);
    try {
      final id = await _service.createGame(me);
      if (!mounted) return;
      _openBoard(id);
    } catch (e) {
      _toast('Gagal membuat room: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(GameModel g) async {
    final me = context.read<AuthProvider>().profile;
    if (me == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.joinGame(g.id, me);
      if (!mounted) return;
      _openBoard(g.id);
    } on GameException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Gagal bergabung: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('XOX Online')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: CustomButton(
              text: 'Buat room baru',
              icon: Icons.add_rounded,
              isLoading: _busy,
              onPressed: _createRoom,
            ),
          ),

          // ---- Game saya
          _sectionTitle('Game kamu'),
          StreamBuilder<List<GameModel>>(
            stream: _myGames,
            builder: (context, snap) {
              if (snap.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Gagal memuat game kamu'),
                );
              }
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final games = snap.data!;
              if (games.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Tidak ada game berjalan',
                      style: TextStyle(color: AppColors.textSecondary)),
                );
              }
              return Column(
                children: [
                  for (final g in games)
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primaryLight,
                        child: Icon(Icons.grid_3x3_rounded,
                            color: AppColors.primaryDark),
                      ),
                      title: Text(g.status == GameStatus.waiting
                          ? 'Menunggu lawan...'
                          : 'Lawan: ${g.opponentOf(_myUid) == g.playerXId ? g.playerXName : g.playerOName}'),
                      subtitle: Text(g.status == GameStatus.waiting
                          ? 'Room dibuat ${formatClock(g.createdAt)}'
                          : (g.isMyTurn(_myUid) ? 'Giliranmu!' : 'Giliran lawan')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openBoard(g.id),
                    ),
                ],
              );
            },
          ),

          // ---- Room terbuka
          _sectionTitle('Room terbuka'),
          StreamBuilder<List<GameModel>>(
            stream: _openRooms,
            builder: (context, snap) {
              if (snap.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Gagal memuat room'),
                );
              }
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rooms =
                  snap.data!.where((g) => g.playerXId != _myUid).toList();
              if (rooms.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Belum ada room. Buat room dan ajak temanmu!',
                      style: TextStyle(color: AppColors.textSecondary)),
                );
              }
              return Column(
                children: [
                  for (final g in rooms)
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primaryLight,
                        child: Icon(Icons.sports_esports_rounded,
                            color: AppColors.primaryDark),
                      ),
                      title: Text('Room ${g.playerXName}'),
                      subtitle: Text('Dibuat ${formatClock(g.createdAt)}'),
                      trailing: ElevatedButton(
                        onPressed: _busy ? null : () => _join(g),
                        child: const Text('Gabung'),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// =====================================================================
// PAPAN XOX (real-time dua pemain)
// =====================================================================

class XoxBoardScreen extends StatefulWidget {
  final String gameId;

  const XoxBoardScreen({super.key, required this.gameId});

  @override
  State<XoxBoardScreen> createState() => _XoxBoardScreenState();
}

class _XoxBoardScreenState extends State<XoxBoardScreen> {
  final GameService _service = GameService();
  late final String _myUid;
  late final Stream<GameModel?> _stream;
  bool _moving = false;

  @override
  void initState() {
    super.initState();
    _myUid = context.read<AuthProvider>().firebaseUser!.uid;
    _stream = _service.gameStream(widget.gameId);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _tap(GameModel g, int index) async {
    if (_moving) return;
    if (!g.isMyTurn(_myUid)) {
      if (g.status == GameStatus.playing) _toast('Bukan giliranmu');
      return;
    }
    if (g.board[index].isNotEmpty) return;
    setState(() => _moving = true);
    try {
      await _service.makeMove(g.id, _myUid, index);
    } on GameException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Gagal melangkah: $e');
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  Future<void> _resign(GameModel g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        content: const Text('Menyerah? Lawan akan dinyatakan menang.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Menyerah')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.resign(g.id, _myUid);
    } catch (e) {
      _toast('Gagal: $e');
    }
  }

  Future<void> _cancelRoom(GameModel g) async {
    try {
      await _service.cancelRoom(g.id, _myUid);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _toast('Gagal membatalkan room: $e');
    }
  }

  String _statusText(GameModel g) {
    switch (g.status) {
      case GameStatus.waiting:
        return 'Menunggu lawan bergabung...';
      case GameStatus.playing:
        return g.isMyTurn(_myUid) ? 'Giliranmu' : 'Giliran lawan';
      case GameStatus.finished:
        if (g.winnerId == null) return 'Seri 🤝';
        return g.winnerId == _myUid ? 'Kamu menang 🎉' : 'Kamu kalah 😢';
    }
  }

  Color _statusColor(GameModel g) {
    if (g.status == GameStatus.finished) {
      if (g.winnerId == null) return AppColors.textSecondary;
      return g.winnerId == _myUid ? AppColors.success : AppColors.error;
    }
    if (g.status == GameStatus.playing && g.isMyTurn(_myUid)) {
      return AppColors.primary;
    }
    return AppColors.textSecondary;
  }

  Widget _playerChip(String name, String symbol, bool active, bool isMe) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: active ? AppColors.primaryLight : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? AppColors.primary : AppColors.border,
          width: active ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          Text(symbol,
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: symbol == 'X' ? AppColors.primary : AppColors.error)),
          const SizedBox(height: 2),
          Text(
            name.isEmpty ? '...' : (isMe ? '$name (Kamu)' : name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(GameModel g) {
    final line = GameService.winningLine(g.board);
    final canTap = g.isMyTurn(_myUid) && !_moving;
    return AspectRatio(
      aspectRatio: 1,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: 9,
        itemBuilder: (context, i) {
          final value = g.board[i];
          final isWinCell = line != null && line.contains(i);
          return GestureDetector(
            onTap: canTap ? () => _tap(g, i) : null,
            child: Container(
              decoration: BoxDecoration(
                color: isWinCell ? AppColors.primaryLight : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isWinCell ? AppColors.primary : AppColors.border,
                  width: isWinCell ? 2.5 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.bold,
                  color: value == 'X' ? AppColors.primary : AppColors.error,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('XOX')),
      body: StreamBuilder<GameModel?>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Gagal memuat game'));
          }
          if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final g = snap.data;
          if (g == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Room sudah tidak ada'),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kembali'),
                  ),
                ],
              ),
            );
          }

          final isPlayer = g.symbolOf(_myUid) != null;
          if (!isPlayer) {
            return const Center(child: Text('Kamu bukan pemain di game ini'));
          }
          final isOwner = g.playerXId == _myUid;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _playerChip(
                      g.playerXName,
                      'X',
                      g.status == GameStatus.playing &&
                          g.currentTurn == PlayerSymbol.x,
                      g.playerXId == _myUid,
                    ),
                    const Text('VS',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary)),
                    _playerChip(
                      g.playerOName,
                      'O',
                      g.status == GameStatus.playing &&
                          g.currentTurn == PlayerSymbol.o,
                      g.playerOId == _myUid,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  _statusText(g),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _statusColor(g),
                  ),
                ),
                const SizedBox(height: 20),
                _buildBoard(g),
                const SizedBox(height: 24),
                if (g.status == GameStatus.waiting && isOwner)
                  CustomButton(
                    text: 'Batalkan room',
                    isOutline: true,
                    onPressed: () => _cancelRoom(g),
                  ),
                if (g.status == GameStatus.playing)
                  CustomButton(
                    text: 'Menyerah',
                    isOutline: true,
                    onPressed: () => _resign(g),
                  ),
                if (g.status == GameStatus.finished)
                  CustomButton(
                    text: 'Kembali ke lobi',
                    onPressed: () => Navigator.pop(context),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
