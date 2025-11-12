import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'dart:async'; // <-- Import Timer
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import './packer_b2b_detail_page.dart';
import '../../pages/login_page.dart';

class PackerB2BDashboardPage extends StatefulWidget {
  const PackerB2BDashboardPage({super.key});
  @override
  State<PackerB2BDashboardPage> createState() => _PackerB2BDashboardPageState();
}

class _PackerB2BDashboardPageState extends State<PackerB2BDashboardPage> {
  Timer? _pollingTimer; // <-- BARU: Timer untuk polling
  final MobileScannerController _scannerController = MobileScannerController();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode(); // <-- BARU: Tambahkan FocusNode

  @override
  void initState() {
    super.initState();
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (authProvider.isLoggedIn) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(authProvider.user!.division);
      }
      _searchFocusNode.requestFocus(); // <-- BARU: Fokus ke input
    });

    _startPolling(authProvider.user!.division); // <-- BARU: Mulai polling
  }

  // --- FUNGSI BARU UNTUK POLLING ---
  void _startPolling(String division) {
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(division);
      }
    });
  }
  // --- AKHIR FUNGSI POLLING ---

  @override
  void dispose() {
    _pollingTimer?.cancel(); // <-- BARU: Hentikan timer
    _scannerController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose(); // <-- BARU: Dispose FocusNode
    super.dispose();
  }

  // Fungsi untuk menampilkan scanner dalam dialog (TIDAK BERUBAH)
  void _showScannerDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Scan Picklist"),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null) {
                Navigator.of(context).pop();
                _searchController.text = code;
                _processScannedId(code);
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

  // Fungsi untuk memproses hasil scan atau input manual
  void _processScannedId(String scannedId) {
    if (!mounted || scannedId.isEmpty) return;
    try {
      final provider = Provider.of<PicklistProvider>(context, listen: false);
      final task = provider.tasks.firstWhere(
        (task) => task.receiptNumber == scannedId || task.pickId == scannedId,
        orElse: () => throw Exception('Not Found'),
      );

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PackerB2BDetailPage(initialReceiptNumber: task.receiptNumber),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("ID Pick atau No. Resi tidak ditemukan."),
          backgroundColor: Colors.red,
        ),
      );
    }
    _searchController.clear(); // Kosongkan field setelah submit
    _searchFocusNode.requestFocus(); // Kembalikan fokus
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tugas Packer B2B'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout', // <-- Tambahkan tooltip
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
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.only(left: 16.0),
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode, // <-- Terapkan FocusNode
                  decoration: InputDecoration(
                    labelText: 'Cari ID Pick atau No. Pesanan',
                    border: InputBorder.none,
                    suffixIcon: IconButton(
                      tooltip: 'Scan Picklist',
                      icon: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.orange,
                      ),
                      onPressed: _showScannerDialog,
                    ),
                  ),
                  onSubmitted: _processScannedId,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                'Daftar Tugas Pengepakan:',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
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

                  // --- LOGIKA PENGURUTAN BARU (Berdasarkan Total Progres) ---
                  final sortedTasks = List<PicklistTask>.from(provider.tasks);
                  sortedTasks.sort((a, b) {
                    // Hitung total progres untuk a (max 3.0)
                    double aTotalProgress =
                        a.pickerProgress + a.checkerProgress + a.packerProgress;
                    // Hitung total progres untuk b (max 3.0)
                    double bTotalProgress =
                        b.pickerProgress + b.checkerProgress + b.packerProgress;

                    // Urutkan dari terkecil ke terbesar
                    // Ini akan menempatkan progres terbesar (3.0) di paling bawah
                    return aTotalProgress.compareTo(bTotalProgress);
                  });
                  // --- AKHIR PENGURUTAN ---

                  return RefreshIndicator(
                    onRefresh: () =>
                        provider.fetchPicklists(authProvider.user!.division),
                    child: ListView.builder(
                      itemCount: sortedTasks
                          .length, // Gunakan list yang sudah diurutkan
                      itemBuilder: (context, index) {
                        final task = sortedTasks[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            vertical: 6.0,
                            horizontal: 8.0,
                          ),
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
                                Text(
                                  task.receiptNumber, // Tampilkan No. Resi juga
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  "Picker: ${(task.pickerProgress * 100).toStringAsFixed(0)}%",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: task.pickerProgress,
                                  color: Colors.blue,
                                  backgroundColor: Colors.grey[300],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "Checker: ${(task.checkerProgress * 100).toStringAsFixed(0)}%",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: task.checkerProgress,
                                  color: Colors.teal,
                                  backgroundColor: Colors.grey[300],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "Packer Anda: ${(task.packerProgress * 100).toStringAsFixed(0)}%",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: task.packerProgress,
                                  color: Colors.orange,
                                  backgroundColor: Colors.grey[300],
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
                                  builder: (context) => PackerB2BDetailPage(
                                    initialReceiptNumber: task.receiptNumber,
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
