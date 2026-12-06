import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';

class LoginHistoryScreen extends StatefulWidget {
  const LoginHistoryScreen({super.key});

  @override
  State<LoginHistoryScreen> createState() => _LoginHistoryScreenState();
}

class _LoginHistoryScreenState extends State<LoginHistoryScreen> {
  late final Stream<List<LoginRecord>> _stream;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _stream = auth.service.loginHistoryStream(auth.firebaseUser!.uid);
  }

  IconData _iconFor(String platform) {
    final p = platform.toLowerCase();
    if (p.contains('ios')) return Icons.phone_iphone_rounded;
    return Icons.phone_android_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat login')),
      body: StreamBuilder<List<LoginRecord>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Gagal memuat riwayat login'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(child: Text('Belum ada riwayat login'));
          }
          return ListView(
            children: [
              Container(
                color: AppColors.primaryLight,
                padding: const EdgeInsets.all(14),
                child: const Text(
                  'Kalau ada perangkat yang tidak kamu kenal, segera ganti '
                  'password akun Google kamu.',
                  style: TextStyle(color: AppColors.primaryDark, fontSize: 13),
                ),
              ),
              for (var i = 0; i < list.length; i++)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(_iconFor(list[i].platform),
                        color: AppColors.primaryDark),
                  ),
                  title: Text(list[i].device),
                  subtitle: Text(
                    '${list[i].platform} • Google\n${formatDateTimeFull(list[i].loginAt)}',
                  ),
                  isThreeLine: true,
                  trailing: i == 0
                      ? const Text('Terbaru',
                          style: TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w600,
                              fontSize: 12))
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
