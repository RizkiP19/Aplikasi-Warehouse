import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async'; // Import Timer
import 'package:mobile_scanner/mobile_scanner.dart'; // Import MobileScanner

// Sesuaikan path jika berbeda
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import './picker_b2b_detail_page.dart';
import '../../login_page.dart';

class PickerB2BDashboardPage extends StatefulWidget {
  const PickerB2BDashboardPage({super.key});

  @override
  State<PickerB2BDashboardPage> createState() => _PickerB2BDashboardPageState();
}

class _PickerB2BDashboardPageState extends State<PickerB2BDashboardPage> {
  Timer? _pollingTimer;

  final _pickIdController = TextEditingController();
  final _pickIdFocusNode = FocusNode();

  // Controller untuk scanner di dialog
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
        // Cek mounted sebelum akses provider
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
    // Pastikan kamera dimulai sebelum dialog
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
                _scannerController.stop(); // Hentikan kamera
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
              _scannerController.stop(); // Hentikan kamera
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
    // Kembalikan fokus setelah dialog ditutup
    if (mounted) _pickIdFocusNode.requestFocus();
  }

  /// Memproses ID yang di-scan atau di-input manual, termasuk pengecekan keberadaan task
  void _processScannedId(String scannedId) {
    if (scannedId.isEmpty) return;
    if (!mounted) return;

    final provider = Provider.of<PicklistProvider>(context, listen: false);
    PicklistTask? task; // Gunakan nullable untuk menampung hasil
    bool found = false; // Flag untuk menandakan task valid ditemukan

    try {
      // 1. Coba cari berdasarkan Pick ID.
      //    Jika tidak ketemu, ini akan melempar Exception (sesuai provider Anda)
      task = provider.getTaskByPickId(scannedId);
      found = true; // Jika tidak ada exception, berarti ditemukan
    } catch (e) {
      // 2. Jika Pick ID tidak ketemu (terjadi Exception), coba cari berdasarkan No. Resi.
      //    Ini TIDAK akan melempar exception, tapi bisa mengembalikan task dummy.
      task = provider.getTaskByReceipt(scannedId);

      // 3. Periksa apakah hasil dari getTaskByReceipt adalah task valid
      //    (BUKAN task dummy yang punya pickId 'Memuat...')
      if (task.pickId != 'Memuat...') {
        found = true; // Ditemukan berdasarkan No. Resi
      }
    }

    // 4. Lakukan aksi berdasarkan flag 'found'
    if (found && task != null) {
      // Task valid ditemukan (entah via ID atau Resi) -> Navigasi
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PickerB2BDetailPage(initialReceiptNumber: task!.receiptNumber),
        ),
      );
    } else {
      // Task TIDAK ditemukan ATAU yang ditemukan hanya task dummy -> Tampilkan Error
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
    // Pindahkan pembacaan AuthProvider ke dalam build agar aman
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tugas Picker B2B'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              authProvider.logout();
              // Pastikan navigasi terjadi setelah build selesai jika diperlukan
              // Atau gunakan Navigator.pushAndRemoveUntil di luar build jika memungkinkan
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
                        color: Colors.blue,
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
              'Daftar Tugas Pengambilan:',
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
                    return a.pickerProgress.compareTo(b.pickerProgress);
                  });

                  return RefreshIndicator(
                    onRefresh: () async {
                      // Pastikan user masih login sebelum fetch ulang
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
                        final double progress = task.pickerProgress;
                        final String progressPercent = (progress * 100)
                            .toStringAsFixed(0);

                        return InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PickerB2BDetailPage(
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
                                  LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      'Progres: $progressPercent%',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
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
