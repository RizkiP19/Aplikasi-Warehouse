import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../auth_provider.dart';
import '../../login_page.dart';
import './admin_mp_home_view.dart';
import './admin_mp_import_view.dart';
import './admin_mp_export_view.dart';

class AdminMPPage extends StatefulWidget {
  const AdminMPPage({super.key});

  @override
  State<AdminMPPage> createState() => _AdminMPPageState();
}

class _AdminMPPageState extends State<AdminMPPage> {
  int _selectedIndex = 0;
  final List<Widget> _pages = [
    const AdminMPHomeView(),
    const AdminMpImportView(),
    const AdminMPExportView(),
  ];
  final List<String> _pageTitles = [
    'Dasbor Admin MP',
    'Impor Data MP',
    'Ekspor Laporan MP',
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
      appBar: AppBar(title: Text(_pageTitles[_selectedIndex])),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.deepOrange),
              child: Text(
                'Menu Admin MP',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Home'),
              selected: _selectedIndex == 0,
              onTap: () => _onItemTapped(0),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Impor'),
              selected: _selectedIndex == 1,
              onTap: () => _onItemTapped(1),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Ekspor'),
              selected: _selectedIndex == 2,
              onTap: () => _onItemTapped(2),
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
