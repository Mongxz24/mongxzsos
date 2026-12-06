import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/custom_button.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';

/// Muncul setelah login Google pertama kali: isi nama & nomor WA.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  late final TextEditingController _nameCtrl;
  final TextEditingController _phoneCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: context.read<AuthProvider>().profile?.name ?? '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final phone = AuthService.normalizePhone(_phoneCtrl.text);

    if (name.length < 2) {
      setState(() => _error = 'Nama minimal 2 karakter');
      return;
    }
    if (phone == null) {
      setState(() => _error =
          'Nomor WA tidak valid. Contoh: 08123456789 atau +628123456789');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Setelah berhasil, AuthGate otomatis membuka Home.
      await context.read<AuthProvider>().completeProfile(name: name, phone: phone);
    } on PhoneAlreadyUsedException {
      if (mounted) setState(() => _error = 'Nomor ini sudah dipakai akun lain');
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<AuthProvider>().profile?.email ?? '';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Lengkapi profil'),
        actions: [
          TextButton(
            onPressed: _loading ? null : () => context.read<AuthProvider>().signOut(),
            child: const Text('Ganti akun'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Satu langkah lagi',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              email.isEmpty
                  ? 'Masukkan nama dan nomor WA kamu.'
                  : 'Kamu login sebagai $email.\nMasukkan nama dan nomor WA kamu agar teman bisa menemukanmu.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _nameCtrl,
              maxLength: 30,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama',
                prefixIcon: Icon(Icons.person_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor WA',
                hintText: '08123456789',
                prefixIcon: Icon(Icons.phone_rounded),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 13)),
            ],
            const SizedBox(height: 28),
            CustomButton(
              text: 'Lanjut',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
