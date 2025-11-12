import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import './checker_mp_detail_page.dart'; // Halaman Detail Checker
import '../../login_page.dart';

class CheckerMPDashboardPage extends StatefulWidget {
  const CheckerMPDashboardPage({super.key});

  @override
  State<CheckerMPDashboardPage> createState() => _CheckerMPDashboardPageState();
}

class _CheckerMPDashboardPageState extends State<CheckerMPDashboardPage> {
  final MobileScannerController _scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    // Ambil data picklist saat halaman pertama kali dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.isLoggedIn) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(authProvider.user!.division);
      }
    });
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  // Fungsi untuk menampilkan scanner dalam dialog
  void _showScannerDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Scan ID Picklist"),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null) {
                Navigator.of(context).pop(); // Tutup dialog
                _processScannedId(code); // Proses kode
              }
            },
          ),
        ),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  // Fungsi untuk memproses hasil scan
  void _processScannedId(String scannedId) {
    if (!mounted) return;
    try {
      final provider = Provider.of<PicklistProvider>(context, listen: false);
      // Mencari tugas berdasarkan ID Picklist
      final task = provider.getTaskByPickId(scannedId);

      Navigator.push(
        context,
        MaterialPageRoute(
          // --- PERBAIKAN DI SINI ---
          builder: (context) => CheckerMPDetailPage(
            initialPickId: task.pickId, // Kirim pickId
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll("Exception: ", "")),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tugas Checker MP'),
        backgroundColor: Colors.teal, // Sesuaikan warna
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              authProvider.logout();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginPage()),
                (Route<dynamic> route) => false,
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              onPressed: _showScannerDialog,
              icon: const Icon(Icons.qr_code_scanner, size: 28),
              label: const Text('Scan ID Picklist'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Daftar Tugas Pengecekan:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Consumer<PicklistProvider>(
                builder: (context, provider, child) {
                  if (provider.isLoading && provider.tasks.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (provider.tasks.isEmpty) {
                    return const Center(
                      child: Text("Tidak ada tugas yang tersedia."),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () =>
                        provider.fetchPicklists(authProvider.user!.division),
                    child: ListView.builder(
                      itemCount: provider.tasks.length,
                      itemBuilder: (context, index) {
                        final task = provider.tasks[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8.0),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 16,
                            ),
                            title: Text(
                              task.pickId,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                // Menampilkan progres picker dan checker
                                Text(
                                  "Picker: ${(task.pickerProgress * 100).toStringAsFixed(0)}%",
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: task.pickerProgress,
                                  color: Colors.blue,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "Checker: ${(task.checkerProgress * 100).toStringAsFixed(0)}%",
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: task.checkerProgress,
                                  color: Colors.teal,
                                ),
                              ],
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                              color: Colors.grey,
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  // --- PERBAIKAN DI SINI ---
                                  builder: (context) => CheckerMPDetailPage(
                                    initialPickId: task.pickId, // Kirim pickId
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
