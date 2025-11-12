import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:mobile_scanner/mobile_scanner.dart';

// Sesuaikan path ini dengan struktur proyek Anda
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import '../../../models/pick_item_model.dart';

class PickerB2BDetailPage extends StatefulWidget {
  final String initialReceiptNumber;
  const PickerB2BDetailPage({super.key, required this.initialReceiptNumber});

  @override
  State<PickerB2BDetailPage> createState() => _PickerB2BDetailPageState();
}

class _PickerB2BDetailPageState extends State<PickerB2BDetailPage> {
  final _skuController = TextEditingController();
  final _focusNode = FocusNode();
  late String _selectedReceiptNumber;
  Color _feedbackIndicatorColor = Colors.transparent;
  // bool _isScannerVisible = false; // <-- Dihapus, diganti dialog
  final _scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    _selectedReceiptNumber = widget.initialReceiptNumber;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _skuController.dispose();
    _focusNode.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _processScannedSku(String scannedSku) {
    if (scannedSku.isEmpty) return;

    // if (_isScannerVisible) {  <-- Dihapus
    //   setState(() => _isScannerVisible = false);
    // }

    final picklistProvider = Provider.of<PicklistProvider>(
      context,
      listen: false,
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Lakukan validasi kuantitas di sisi aplikasi terlebih dahulu
    try {
      final task = picklistProvider.getTaskByReceipt(_selectedReceiptNumber);
      final item = task.items.firstWhere((i) => i.sku == scannedSku);

      if (item.qtyScan >= item.qty) {
        _showErrorDialog(
          'Kuantitas Terpenuhi',
          'SKU ${item.sku} sudah selesai di-scan.',
        );
        _skuController.clear();
        _focusNode.requestFocus();
        return;
      }
    } catch (e) {
      // Error akan ditangani oleh catch di bawah jika SKU tidak ditemukan
    }

    try {
      picklistProvider.updateScannedQuantity(
        _selectedReceiptNumber,
        scannedSku,
        authProvider.user!.accountId,
        authProvider.user!.division,
      );
      _showFeedback(isSuccess: true);
    } catch (e) {
      _showFeedback(isSuccess: false);
      _showErrorDialog('SKU Salah', e.toString().replaceAll("Exception: ", ""));
    }

    _skuController.clear();
    _focusNode.requestFocus();
  }

  void _showFeedback({required bool isSuccess}) {
    // (Fungsi ini tidak berubah)
    setState(() {
      _feedbackIndicatorColor = isSuccess ? Colors.green : Colors.red;
    });
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _feedbackIndicatorColor = Colors.transparent);
    });
  }

  Future<void> _showErrorDialog(String title, String content) {
    // (Fungsi ini tidak berubah)
    if (!mounted) return Future.value();
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: TextStyle(color: Colors.red[700])),
        content: Text(content),
        actions: [
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  // --- FUNGSI BARU: Menampilkan scanner dalam dialog (pop-up) ---
  // --- Diadaptasi dari PickerB2BDashboardPage ---
  Future<void> _showScannerDialog() async {
    // Mulai kamera sebelum dialog muncul
    await _scannerController.start();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Scan SKU Barang"),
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
                _processScannedSku(code); // Proses kode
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

    // Setelah dialog ditutup (baik sukses atau batal)
    // Kembalikan fokus ke text field
    _focusNode.requestFocus();
  }
  // --- AKHIR FUNGSI BARU ---

  @override
  Widget build(BuildContext context) {
    final picklistProvider = context.watch<PicklistProvider>();
    final task = picklistProvider.getTaskByReceipt(_selectedReceiptNumber);

    return Scaffold(
      appBar: AppBar(
        title: Text('Picking B2B: ${task.pickId}'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildInfoSection(task),
          _buildInfoNoPesananSection(task),
          _buildSkuInputCard(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 5,
            color: _feedbackIndicatorColor,
          ),

          // if (_isScannerVisible) _buildScannerView(), // <-- Dihapus
          Expanded(child: _buildItemTableView(task)),
        ],
      ),
    );
  }

  Widget _buildInfoSection(PicklistTask task) {
    // (Fungsi ini tidak berubah)
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'ID Pick:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                task.pickId,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoNoPesananSection(PicklistTask task) {
    // (Fungsi ini tidak berubah)
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'No. Pesanan:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                task.receiptNumber,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkuInputCard() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _skuController,
                  focusNode: _focusNode,
                  decoration: const InputDecoration(
                    labelText: 'Masukkan atau Scan SKU',
                    border: InputBorder.none,
                  ),
                  onSubmitted: _processScannedSku,
                ),
              ),
              IconButton(
                // --- PERUBAHAN ---
                icon: const Icon(
                  Icons.qr_code_scanner, // Icon statis
                  color: Colors.blue,
                ),
                tooltip: 'Buka Scanner', // Tooltip statis
                onPressed: _showScannerDialog, // Panggil dialog
                // --- AKHIR PERUBAHAN ---
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget _buildScannerView() { ... } // <-- Seluruh fungsi ini dihapus

  // --- FUNGSI TABEL (Tidak ada perubahan di sini) ---
  Widget _buildItemTableView(PicklistTask task) {
    final sortedItems = List<PickItem>.from(task.items);
    sortedItems.sort((a, b) {
      final isACompleted = a.qtyScan >= a.qty;
      final isBCompleted = b.qtyScan >= b.qty;
      if (isACompleted && !isBCompleted) return 1;
      if (!isACompleted && isBCompleted) return -1;

      // Menggunakan 'lokasi' (jika ada) atau 'sku' sebagai fallback
      final lokasiA = a.lokasi ?? a.sku;
      final lokasiB = b.lokasi ?? b.sku;
      return lokasiA.compareTo(lokasiB);
    });

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('SKU')),
            DataColumn(label: Text('Deskripsi')),
            DataColumn(label: Text('Variasi')),
            DataColumn(label: Text('Lokasi')),
            DataColumn(label: Text('Qty')),
            DataColumn(label: Text('Scan Anda')),
          ],
          rows: sortedItems.map((item) {
            final bool isCompleted = item.qtyScan >= item.qty;
            return DataRow(
              color: WidgetStateProperty.resolveWith<Color?>(
                (states) => isCompleted ? Colors.green.shade50 : null,
              ),
              cells: [
                DataCell(Text(item.sku)),
                DataCell(Text(item.description)),
                DataCell(Text(item.variation)),
                DataCell(
                  Text(item.lokasi ?? '-'),
                ), // Tampilkan '-' jika lokasi null
                DataCell(Text(item.qty.toString())),
                DataCell(
                  Text(
                    item.qtyScan.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
