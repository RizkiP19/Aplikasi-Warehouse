import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async'; // Import Timer
import 'package:mobile_scanner/mobile_scanner.dart'; // <-- Import MobileScanner

// Sesuaikan path jika berbeda
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import './checker_b2b_detail_page.dart';
import '../../login_page.dart';

class CheckerB2BDashboardPage extends StatefulWidget {
  const CheckerB2BDashboardPage({super.key});

  @override
  State<CheckerB2BDashboardPage> createState() =>
      _CheckerB2BDashboardPageState();
}

class _CheckerB2BDashboardPageState extends State<CheckerB2BDashboardPage> {
  Timer? _pollingTimer; // Timer untuk polling

  final _pickIdController = TextEditingController();
  final _pickIdFocusNode = FocusNode();
  final MobileScannerController _scannerController = MobileScannerController();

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
      _pickIdFocusNode.requestFocus();
    });

    // Mulai polling hanya jika user login
    if (authProvider.isLoggedIn) {
      _startPolling(authProvider.user!.division);
    }
  }

  void _startPolling(String division) {
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(division);
      } else {
        timer.cancel(); // Hentikan timer jika widget sudah tidak ada
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _pickIdController.dispose();
    _pickIdFocusNode.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  /// Menampilkan scanner dalam dialog (pop-up)
  Future<void> _showScannerDialog() async {
    await _scannerController.start();
    await showDialog(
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
                _scannerController.stop();
                Navigator.of(context).pop(); // Tutup dialog
                _pickIdController.text = code; // Update field
                _processScannedId(code); // Proses kode
              }
            },
          ),
        ),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () {
              _scannerController.stop();
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
    // Kembalikan fokus setelah dialog ditutup
    if (mounted) _pickIdFocusNode.requestFocus();
  }

  /// Memproses ID yang di-scan atau di-input, dengan pengecekan error
  void _processScannedId(String scannedId) {
    if (scannedId.isEmpty) return;
    if (!mounted) return;

    final provider = Provider.of<PicklistProvider>(context, listen: false);
    PicklistTask? task; // Gunakan nullable
    bool found = false; // Flag penanda task valid ditemukan

    try {
      // 1. Coba cari berdasarkan Pick ID (melempar Exception jika gagal)
      task = provider.getTaskByPickId(scannedId);
      found = true; // Jika lolos, berarti ditemukan
    } catch (e) {
      // 2. Jika Pick ID gagal, coba cari berdasarkan Receipt Number
      task = provider.getTaskByReceipt(scannedId);

      // 3. Cek apakah hasil getTaskByReceipt valid (bukan dummy)
      if (task.pickId != 'Memuat...') {
        found = true; // Ditemukan berdasarkan Receipt Number
      } else {
        task = null; // Anggap tidak ditemukan jika hanya dummy
      }
    }

    // 4. Lakukan aksi berdasarkan flag 'found'
    if (found && task != null) {
      // Task valid ditemukan -> Navigasi
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              CheckerB2BDetailPage(initialReceiptNumber: task!.receiptNumber),
        ),
      );
    } else {
      // Task TIDAK ditemukan -> Tampilkan Error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "ID Pick atau No. Pesanan '$scannedId' tidak ditemukan.",
          ),
          backgroundColor: Colors.red,
        ),
      );
    }

    // Selalu bersihkan field dan fokus ulang
    _pickIdController.clear();
    _pickIdFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tugas Checker B2B'),
        backgroundColor: Colors.teal,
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
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.only(left: 16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pickIdController,
                        focusNode: _pickIdFocusNode,
                        decoration: const InputDecoration(
                          labelText: 'Masukkan atau Scan ID Pick / No. Pesanan',
                          border: InputBorder.none,
                        ),
                        onSubmitted: _processScannedId,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.teal,
                      ),
                      tooltip: 'Scan Barcode',
                      onPressed: _showScannerDialog, // Panggil dialog
                    ),
                  ],
                ),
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

                  // Sorting
                  final sortedTasks = List<PicklistTask>.from(provider.tasks);
                  sortedTasks.sort((a, b) {
                    double aTotalProgress =
                        a.pickerProgress + a.checkerProgress;
                    double bTotalProgress =
                        b.pickerProgress + b.checkerProgress;
                    return aTotalProgress.compareTo(bTotalProgress);
                  });

                  return RefreshIndicator(
                    onRefresh: () async {
                      if (authProvider.isLoggedIn) {
                        await provider.fetchPicklists(
                          authProvider.user!.division,
                        );
                      }
                    },
                    child: ListView.builder(
                      itemCount: sortedTasks.length,
                      itemBuilder: (context, index) {
                        final task = sortedTasks[index];

                        return InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => CheckerB2BDetailPage(
                                  initialReceiptNumber: task.receiptNumber,
                                ),
                              ),
                            );
                          },
                          child: Card(
                            margin: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          task.pickId,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 16,
                                        color: Colors.grey,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    task.receiptNumber,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 12),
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
                                  const SizedBox(height: 8),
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
                                ],
                              ),
                            ),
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
