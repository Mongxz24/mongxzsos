import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../constants/app_colors.dart';

/// Dialog cari teman lewat nomor WA. Return UserModel kalau ketemu.
Future<UserModel?> showPhoneLookupDialog(
  BuildContext context, {
  required String myUid,
}) {
  return showDialog<UserModel>(
    context: context,
    builder: (_) => _PhoneLookupDialog(myUid: myUid),
  );
}

class _PhoneLookupDialog extends StatefulWidget {
  final String myUid;
  const _PhoneLookupDialog({required this.myUid});

  @override
  State<_PhoneLookupDialog> createState() => _PhoneLookupDialogState();
}

class _PhoneLookupDialogState extends State<_PhoneLookupDialog> {
  final TextEditingController _ctrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final raw = _ctrl.text;
    if (raw.trim().isEmpty) {
      setState(() => _error = 'Masukkan nomor WA');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = context.read<AuthProvider>().service;
      final user = await service.findUserByPhone(raw);
      if (!mounted) return;
      if (user == null) {
        setState(() {
          _loading = false;
          _error = 'Nomor ini belum terdaftar di Mongxzsos';
        });
        return;
      }
      if (user.uid == widget.myUid) {
        setState(() {
          _loading = false;
          _error = 'Itu nomor kamu sendiri';
        });
        return;
      }
      Navigator.pop(context, user);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal mencari: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.background,
      title: const Text('Cari lewat nomor WA'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.phone,
            autofocus: true,
            onSubmitted: (_) => _search(),
            decoration: const InputDecoration(
              hintText: '08123456789 / +628123456789',
              prefixIcon: Icon(Icons.phone_rounded),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!,
                style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: _loading ? null : _search,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Cari'),
        ),
      ],
    );
  }
}
