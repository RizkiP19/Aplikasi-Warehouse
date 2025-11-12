import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';
import 'dart:async'; // Import Timer

// Sesuaikan path jika berbeda
import '../../../picklist_provider.dart';
import '../../../auth_provider.dart';
import './admin_b2b_detail_page.dart'; // Navigasi ke halaman detail B2B

class AdminB2BHomeView extends StatefulWidget {
  const AdminB2BHomeView({super.key});

  @override
  State<AdminB2BHomeView> createState() => _AdminB2BHomeViewState();
}

class _AdminB2BHomeViewState extends State<AdminB2BHomeView> {
  DateTime? _selectedDate;
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _scannerController = MobileScannerController();
  Timer? _pollingTimer;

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
      _searchFocusNode.requestFocus();
    });

    // Mulai polling hanya jika user login
    if (authProvider.isLoggedIn) {
      _startPolling(authProvider.user!.division);
    }
  }

  void _startPolling(String division) {
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      // Hanya poll jika tidak ada filter tanggal aktif
      if (mounted && _selectedDate == null) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(division);
      } else if (!mounted) {
        timer.cancel(); // Hentikan jika widget di-dispose
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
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
                _searchController.text = code; // Update field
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
    if (mounted) _searchFocusNode.requestFocus();
  }

  /// Memproses ID yang di-scan atau di-input, dengan pengecekan error
  void _processScannedId(String scannedId) {
    if (scannedId.isEmpty) return;
    if (!mounted) return;

    final provider = Provider.of<PicklistProvider>(context, listen: false);
    PicklistTask? task; // Gunakan nullable
    bool found = false; // Flag penanda task valid ditemukan

    try {
      // 1. Coba cari berdasarkan No. Resi terlebih dahulu.
      task = provider.getTaskByReceipt(scannedId);

      // 2. Cek apakah hasil getTaskByReceipt valid (bukan dummy)
      if (task.pickId != 'Memuat...') {
        found = true; // Ditemukan berdasarkan No. Resi
      } else {
        // Jika hanya task dummy, lempar error agar ditangkap catch
        throw Exception('Dummy task found by receipt, try Pick ID');
      }
    } catch (e) {
      // 3. Jika No. Resi tidak ketemu ATAU hanya dummy, coba cari berdasarkan Pick ID.
      try {
        task = provider.getTaskByPickId(scannedId);
        found = true; // Jika tidak ada exception, berarti ditemukan by Pick ID
      } catch (innerE) {
        // Jika Pick ID juga tidak ketemu (exception), task tetap null, found tetap false
        task = null;
        found = false;
      }
    }

    // 4. Lakukan aksi berdasarkan flag 'found'
    if (found && task != null) {
      // Task valid ditemukan -> Navigasi
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              AdminB2BDetailPage(initialReceiptNumber: task!.receiptNumber),
        ),
      );
    } else {
      // Task TIDAK ditemukan -> Tampilkan Error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error: ID Pick atau No. Pesanan "$scannedId" tidak ditemukan.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }

    // Selalu bersihkan field dan fokus ulang
    _searchController.clear();
    _searchFocusNode.requestFocus();
  }

  void _resetFilters() {
    setState(() {
      _selectedDate = null;
      _searchController.clear();

      // Tidak perlu ambil authProvider lagi, cukup panggil fetchAllTasks
      Provider.of<PicklistProvider>(context, listen: false).fetchAllTasks();
    });
    _searchFocusNode.requestFocus();
  }

  Future<void> _selectDate(BuildContext context) async {
    final provider = Provider.of<PicklistProvider>(context, listen: false);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        provider.filterTasksByDate(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PicklistProvider>(
      builder: (context, provider, child) {
        // Pindahkan AuthProvider ke sini jika diperlukan untuk RefreshIndicator
        final authProvider = Provider.of<AuthProvider>(context, listen: false);

        if (provider.isLoading && provider.tasks.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Sorting
        final sortedTasks = List<PicklistTask>.from(provider.tasks);
        sortedTasks.sort((a, b) {
          double aTotalProgress =
              a.pickerProgress + a.checkerProgress + a.packerProgress;
          double bTotalProgress =
              b.pickerProgress + b.checkerProgress + b.packerProgress;
          return aTotalProgress.compareTo(bTotalProgress);
        });

        return Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          decoration: const InputDecoration(
                            labelText: 'Langsung ke ID Pick / No. Pesanan',
                            hintText: 'Ketik atau Scan...',
                            border: InputBorder.none,
                          ),
                          onSubmitted: _processScannedId,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Scan Barcode',
                        icon: const Icon(
                          Icons.qr_code_scanner, // Icon statis
                          color: Colors.black, // Warna disesuaikan
                        ),
                        onPressed: _showScannerDialog, // Panggil dialog
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _selectedDate == null
                          ? 'Filter Tanggal'
                          : 'Tanggal: ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}',
                    ),
                    onPressed: () => _selectDate(context),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Reset'),
                    onPressed: _resetFilters,
                  ),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: provider.tasks.isEmpty && !provider.isLoading
                    ? const Center(
                        child: Text(
                          "Tidak ada tugas pada filter yang dipilih.",
                        ),
                      )
                    : RefreshIndicator(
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
                            bool isTaskCompleted = task.status == 'selesai';

                            return Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              elevation: 2,
                              color: isTaskCompleted ? Colors.grey[200] : null,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                  horizontal: 16,
                                ),
                                title: Text(
                                  task.pickId,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.receiptNumber, // No. Pesanan
                                      style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    _buildProgressRow(
                                      "Picker",
                                      task.pickerProgress,
                                      Colors.blue,
                                    ),
                                    _buildProgressRow(
                                      "Checker",
                                      task.checkerProgress,
                                      Colors.teal,
                                    ),
                                    _buildProgressRow(
                                      "Packer",
                                      task.packerProgress,
                                      Colors.orange,
                                    ),
                                  ],
                                ),
                                onTap: () =>
                                    _processScannedId(task.receiptNumber),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Widget Helper (Tidak Berubah) ---
  Widget _buildProgressRow(String title, double progress, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "$title: ${(progress * 100).toStringAsFixed(0)}%",
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: progress,
            color: color,
            backgroundColor: Colors.grey[300],
          ),
        ],
      ),
    );
  }
}
