import 'package:flutter/material.dart';

class PermanentPasswordDialog extends StatefulWidget {
  const PermanentPasswordDialog({super.key, required this.onConfirm});
  final Future<void> Function(String password) onConfirm;

  @override
  State<PermanentPasswordDialog> createState() => _PermanentPasswordDialogState();
}

class _PermanentPasswordDialogState extends State<PermanentPasswordDialog> {
  final _controller = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _controller.text.trim();
    final confirm = _confirmController.text.trim();
    if (password.length != 6) {
      setState(() => _error = '密码必须为6位');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9]+$').hasMatch(password)) {
      setState(() => _error = '密码只能包含字母和数字');
      return;
    }
    if (!RegExp(r'[a-zA-Z]').hasMatch(password) || !RegExp(r'[0-9]').hasMatch(password)) {
      setState(() => _error = '密码必须包含字母和数字的组合');
      return;
    }
    if (password != confirm) {
      setState(() => _error = '两次输入不一致');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onConfirm(password);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('设置永久密码'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            obscureText: true,
            decoration: const InputDecoration(labelText: '密码(6位字母+数字)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmController,
            obscureText: true,
            decoration: const InputDecoration(labelText: '确认密码'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('确定'),
        ),
      ],
    );
  }
}
