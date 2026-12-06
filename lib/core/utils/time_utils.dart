String _two(int n) => n.toString().padLeft(2, '0');

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Contoh: 09:05
String formatClock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// Hari ini -> jam, kemarin -> "Kemarin", selain itu -> dd/MM/yyyy
String formatChatTime(DateTime t) {
  if (t.millisecondsSinceEpoch == 0) return '';
  final now = DateTime.now();
  if (_sameDay(t, now)) return formatClock(t);
  if (_sameDay(t, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  return '${_two(t.day)}/${_two(t.month)}/${t.year}';
}

/// Contoh: 05/12/2026 09:05
String formatDateTimeFull(DateTime t) =>
    '${_two(t.day)}/${_two(t.month)}/${t.year} ${formatClock(t)}';

String presenceText(bool isOnline, DateTime? lastSeen) {
  if (isOnline) return 'online';
  if (lastSeen == null) return '';
  final now = DateTime.now();
  if (_sameDay(lastSeen, now)) {
    return 'terakhir dilihat ${formatClock(lastSeen)}';
  }
  return 'terakhir dilihat ${formatChatTime(lastSeen)}';
}

/// 83000 ms -> 01:23
String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${_two(m)}:${_two(s)}';
}
