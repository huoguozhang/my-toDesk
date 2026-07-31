import 'package:flutter/material.dart';

import '../widgets/sidebar.dart';
import '../../home/views/home_page.dart';
import '../../device_list/views/device_list_page.dart';
import '../../settings/views/settings_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  static const _pages = <Widget>[
    HomePage(),
    DeviceListPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          Sidebar(
            selectedIndex: _selectedIndex,
            onTabChanged: (index) => setState(() => _selectedIndex = index),
          ),
          Expanded(child: _pages[_selectedIndex]),
        ],
      ),
    );
  }
}
