import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../ui/core/widgets/clickable.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../auth/views/profile_edit_page.dart';

class Sidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabChanged;

  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onTabChanged,
  });

  static const _tabs = [
    _TabItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: '主页'),
    _TabItem(icon: Icons.devices_outlined, activeIcon: Icons.devices, label: '设备列表'),
    _TabItem(icon: Icons.settings_outlined, activeIcon: Icons.settings, label: '高级设置'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final user = auth.user;

    return Container(
      width: 200,
      color: const Color(0xFF1E1E2E),
      child: Column(
        children: [
          // 顶部用户信息
          Clickable(
            onTap: () => _showProfileEdit(context),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.blueAccent,
                    child: Text(
                      user?.avatarText ?? '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.nickname ?? '未登录',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'v${AppConstants.appVersion}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(color: Colors.white24, height: 1),
          // Tab 列表
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _tabs.length,
              itemBuilder: (_, index) {
                final tab = _tabs[index];
                final isSelected = index == selectedIndex;
                return _buildTabItem(tab, isSelected, () => onTabChanged(index));
              },
            ),
          ),
          // 底部退出按钮
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () => auth.logout(),
                icon: const Icon(Icons.logout, color: Colors.white54, size: 18),
                label: const Text(
                  '退出登录',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(_TabItem tab, bool isSelected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      mouseCursor: SystemMouseCursors.click,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            Icon(
              isSelected ? tab.activeIcon : tab.icon,
              color: isSelected ? Colors.blueAccent : Colors.white60,
              size: 20,
            ),
            const SizedBox(width: 12),
            Text(
              tab.label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white60,
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showProfileEdit(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const ProfileEditPage(),
    );
  }
}

class _TabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _TabItem({required this.icon, required this.activeIcon, required this.label});
}
