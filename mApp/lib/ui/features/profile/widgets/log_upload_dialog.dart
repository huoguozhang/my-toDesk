import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logger/logger.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/constants/app_constants.dart';

enum _TimeRange {
  oneHour('最近 1 小时', Duration(hours: 1)),
  sixHours('最近 6 小时', Duration(hours: 6)),
  twentyFourHours('最近 24 小时', Duration(hours: 24));

  const _TimeRange(this.label, this.duration);
  final String label;
  final Duration duration;
}

Future<void> showLogUploadDialog(BuildContext context) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _LogUploadDialog(),
  );
}

class _LogUploadDialog extends StatefulWidget {
  const _LogUploadDialog();

  @override
  State<_LogUploadDialog> createState() => _LogUploadDialogState();
}

class _LogUploadDialogState extends State<_LogUploadDialog> {
  _TimeRange _selected = _TimeRange.oneHour;
  bool _uploading = false;
  String? _logId;
  String? _error;

  String get _platform => Platform.isIOS ? 'ios' : 'android';

  Future<void> _upload() async {
    setState(() {
      _uploading = true;
      _error = null;
      _logId = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AppConstants.keyToken) ?? '';
      final deviceCode = prefs.getString(AppConstants.keyDeviceCode) ?? '';

      final now = DateTime.now();
      final start = now.subtract(_selected.duration);

      final logId = await LoggerService.instance.upload(
        baseUrl: AppConfig.serverBaseUrl,
        token: token,
        deviceCode: deviceCode,
        platform: _platform,
        appVersion: AppConstants.APP_VERSION,
        start: start,
        end: now,
        uploadPath: '/m-app/log/upload',
      );

      if (!mounted) return;
      setState(() {
        _uploading = false;
        if (logId != null) {
          _logId = logId;
        } else {
          _error = '该时间段内无日志或上传失败';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = '上传失败: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('上传日志'),
      content: _buildContent(),
      actions: _buildActions(),
    );
  }

  Widget _buildContent() {
    if (_uploading) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('正在上传...'),
        ],
      );
    }

    if (_logId != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 48),
          const SizedBox(height: 12),
          const Text('上传成功'),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: SelectableText(
                  _logId!,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _logId!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制 logId')),
                  );
                },
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('选择时间范围：'),
        const SizedBox(height: 12),
        ...(_TimeRange.values.map((range) => RadioListTile<_TimeRange>(
              title: Text(range.label),
              value: range,
              groupValue: _selected,
              onChanged: (v) => setState(() => _selected = v!),
            ))),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ],
    );
  }

  List<Widget> _buildActions() {
    if (_logId != null) {
      return [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ];
    }

    return [
      TextButton(
        onPressed: _uploading ? null : () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      ElevatedButton(
        onPressed: _uploading ? null : _upload,
        child: const Text('上传'),
      ),
    ];
  }
}