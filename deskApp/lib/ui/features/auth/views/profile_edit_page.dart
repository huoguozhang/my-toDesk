import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../view_models/auth_view_model.dart';

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _nicknameCtrl;
  final _oldPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  bool _changingPassword = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthViewModel>();
    _nicknameCtrl = TextEditingController(text: auth.user?.nickname ?? '');
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _oldPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveNickname() async {
    final auth = context.read<AuthViewModel>();
    final success = await auth.updateNickname(_nicknameCtrl.text.trim());
    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('昵称已更新')),
      );
    }
  }

  Future<void> _savePassword() async {
    if (_oldPasswordCtrl.text.isEmpty || _newPasswordCtrl.text.isEmpty) return;
    final auth = context.read<AuthViewModel>();
    final success = await auth.changePassword(
      _oldPasswordCtrl.text,
      _newPasswordCtrl.text,
    );
    if (mounted) {
      if (success) {
        _oldPasswordCtrl.clear();
        _newPasswordCtrl.clear();
        setState(() => _changingPassword = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密码已修改')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('编辑资料', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // 头像
              Center(
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.blueAccent,
                  child: Text(
                    auth.user?.avatarText ?? '?',
                    style: const TextStyle(color: Colors.white, fontSize: 24),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  auth.user?.username ?? '',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ),
              const SizedBox(height: 20),
              // 昵称
              TextField(
                controller: _nicknameCtrl,
                decoration: const InputDecoration(
                  labelText: '昵称',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _saveNickname,
                  child: const Text('保存昵称'),
                ),
              ),
              const SizedBox(height: 16),
              // 修改密码
              if (!_changingPassword)
                TextButton(
                  onPressed: () => setState(() => _changingPassword = true),
                  child: const Text('修改密码'),
                )
              else ...[
                const Divider(),
                const SizedBox(height: 8),
                TextField(
                  controller: _oldPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '旧密码',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _newPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '新密码',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (auth.error != null) ...[
                  const SizedBox(height: 8),
                  Text(auth.error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _changingPassword = false),
                      child: const Text('取消'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _savePassword,
                      child: const Text('确认修改'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
