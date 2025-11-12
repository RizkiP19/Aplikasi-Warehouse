import 'package:aplikasi_picker/pages/admin/b2b/admin_performance_view_b2b.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../auth_provider.dart';
import '../../login_page.dart';
import './admin_b2b_home_view.dart';
import './admin_b2b_import_view.dart';
import './admin_b2b_export_view.dart';

class AdminB2BPage extends StatefulWidget {
  const AdminB2BPage({super.key});

  @override
  State<AdminB2BPage> createState() => _AdminB2BPageState();
}

class _AdminB2BPageState extends State<AdminB2BPage> {
  int _selectedIndex = 0;
  final List<Widget> _pages = [
    const AdminB2BHomeView(),
    const AdminPerformanceViewB2B(),
    const AdminB2bImportView(),
    const AdminB2BExportView(),
  ];
  final List<String> _pageTitles = [
    'Dasbor Admin B2B',
    'Performance B2B',
    'Impor Data B2B',
    'Ekspor Laporan B2B',
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_pageTitles[_selectedIndex]),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.black),
              child: Text(
                'Menu Admin B2B',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Home'),
              onTap: () => _onItemTapped(0),
            ),
            ListTile(
              leading: const Icon(Icons.speed),
              title: const Text('Performance'),
              onTap: () => _onItemTapped(1),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Impor'),
              onTap: () => _onItemTapped(2),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Ekspor'),
              onTap: () => _onItemTapped(3),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () {
                Provider.of<AuthProvider>(context, listen: false).logout();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                  (Route<dynamic> route) => false,
                );
              },
            ),
          ],
        ),
      ),
      body: _pages[_selectedIndex],
    );
  }
}
