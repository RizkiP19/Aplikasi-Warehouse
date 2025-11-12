import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:mobile_scanner/mobile_scanner.dart';

// Sesuaikan path jika berbeda
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import '../../../models/pick_item_model.dart'; // Pastikan model ini punya scannedPackingDetails

class CheckerB2BDetailPage extends StatefulWidget {
  final String initialReceiptNumber;
  const CheckerB2BDetailPage({super.key, required this.initialReceiptNumber});

  @override
  State<CheckerB2BDetailPage> createState() => _CheckerB2BDetailPageState();
}

class _CheckerB2BDetailPageState extends State<CheckerB2BDetailPage> {
  final _noPackingController = TextEditingController();
  final _skuController = TextEditingController();
  final _focusNodeSku = FocusNode(); // Focus node untuk SKU
  Color _feedbackIndicatorColor = Colors.transparent;
  final _scannerController = MobileScannerController();
  bool _isProcessing = false;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshDetailData(); // Panggil fetch data detail
      _startPolling(); // Mulai polling

      // --- PERUBAHAN DI SINI ---
      _focusNodeSku.requestFocus(); // Otomatis fokus ke field SKU
      // --- AKHIR PERUBAHAN ---
    });
  }

  /// Memulai polling otomatis untuk refresh data
  void _startPolling() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isLoggedIn) return;

    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted && !_isProcessing) {
        _refreshDetailData();
      }
    });
  }

  /// Memanggil fungsi refresh dari provider
  Future<void> _refreshDetailData() async {
    if (_isProcessing) return;
    final provider = context.read<PicklistProvider>();
    final authProvider = context.read<AuthProvider>();
    if (!authProvider.isLoggedIn) return;
    try {
      await provider.refreshCheckerTaskDetail(
        widget.initialReceiptNumber,
        authProvider.user!.division,
      );
    } catch (e) {
      if (mounted && !_isProcessing) {
        _showErrorDialog("Gagal Memuat Ulang Data", e.toString());
      }
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _noPackingController.dispose();
    _skuController.dispose();
    _focusNodeSku.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  /// Memproses SKU yang di-scan atau di-input (Optimistic UI)
  void _processScannedSku(String scannedSku) {
    if (_isProcessing || scannedSku.isEmpty) return;

    final currentNoPacking = _noPackingController.text;
    if (currentNoPacking.isEmpty) {
      _showErrorDialog(
        "No. Packing Kosong",
        "Harap isi No. Packing terlebih dahulu.",
      );
      return;
    }

    setState(() => _isProcessing = true);

    final picklistProvider = Provider.of<PicklistProvider>(
      context,
      listen: false,
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Validasi kuantitas
    try {
      final task = picklistProvider.getTaskByReceipt(
        widget.initialReceiptNumber,
      );
      if (task == null || task.pickId == 'Memuat...') {
        throw Exception('Data task belum termuat atau tidak valid.');
      }
      final item = task.items.firstWhere((i) => i.sku == scannedSku);

      if (item.qtyScanChecker >= item.qty) {
        _showErrorDialog(
          'Kuantitas Terpenuhi',
          'SKU ${item.sku} sudah selesai di-cek.',
        );
        _skuController.clear();
        _focusNodeSku.requestFocus();
        setState(() => _isProcessing = false);
        return;
      }
    } catch (e) {
      _showFeedback(isSuccess: false);
      _showErrorDialog(
        'Error Validasi',
        e.toString().replaceAll("Exception: ", ""),
      );
      _skuController.clear();
      _focusNodeSku.requestFocus();
      setState(() => _isProcessing = false);
      return;
    }

    // Jika validasi lolos, panggil update API
    try {
      // Panggil updateCheckedQuantity (update state lokal & panggil API di background)
      picklistProvider.updateCheckedQuantity(
        widget.initialReceiptNumber,
        scannedSku,
        authProvider.user!.accountId,
        authProvider.user!.division,
        noPacking: currentNoPacking,
      );
      _showFeedback(isSuccess: true); // Indikator sukses

      // Refresh otomatis dihapus untuk mencegah race condition
    } catch (e) {
      _showFeedback(isSuccess: false); // Indikator gagal
      _showErrorDialog(
        'Error Update',
        e.toString().replaceAll("Exception: ", ""),
      );
    } finally {
      if (mounted) {
        _skuController.clear();
        _focusNodeSku.requestFocus(); // Fokus kembali ke SKU
        setState(() => _isProcessing = false);
      }
    }
  }

  /// Menampilkan feedback visual (hijau/merah)
  void _showFeedback({required bool isSuccess}) {
    if (!mounted) return;
    setState(() {
      _feedbackIndicatorColor = isSuccess ? Colors.green : Colors.red;
    });
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _feedbackIndicatorColor = Colors.transparent);
    });
  }

  /// Menampilkan dialog error
  Future<void> _showErrorDialog(String title, String content) {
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

  /// Menampilkan popup scanner AlertDialog
  Future<void> _showScannerDialog({required String scanMode}) async {
    if (_isProcessing) return;
    await _scannerController.start();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(scanMode == 'packing' ? "Scan No. Packing" : "Scan SKU"),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null) {
                _scannerController.stop();
                Navigator.of(context).pop();
                if (scanMode == 'packing') {
                  _noPackingController.text = code;
                  _focusNodeSku.requestFocus();
                } else if (scanMode == 'sku') {
                  _skuController.text = code;
                  _processScannedSku(code);
                }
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
    if (mounted) {
      // Selalu fokuskan ke SKU setelah dialog ditutup
      _focusNodeSku.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final picklistProvider = context.watch<PicklistProvider>();
    final task = picklistProvider.getTaskByReceipt(widget.initialReceiptNumber);

    if (task == null || task.pickId == 'Memuat...') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Memuat...'),
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: picklistProvider.isLoading || _isProcessing
              ? const CircularProgressIndicator()
              : const Text("Data tidak ditemukan atau gagal dimuat."),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Checking B2B: ${task.pickId}'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Data',
            onPressed: _isProcessing ? null : _refreshDetailData,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildInfoIdPickSection(task),
          _buildInfoNoPesananSection(task),
          _buildNoPackingInputCard(),
          _buildSkuInputCard(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 5,
            color: _feedbackIndicatorColor,
          ),
          if (_isProcessing || picklistProvider.isLoading)
            const LinearProgressIndicator(),
          Expanded(child: _buildItemTableView(task)),
        ],
      ),
    );
  }

  Widget _buildInfoIdPickSection(PicklistTask task) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'ID PICK:',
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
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

  Widget _buildNoPackingInputCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: TextField(
            controller: _noPackingController,
            enabled: !_isProcessing,
            decoration: InputDecoration(
              labelText: 'Masukkan atau Scan No. Packing',
              border: InputBorder.none,
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
                onPressed: _isProcessing
                    ? null
                    : () => _showScannerDialog(scanMode: 'packing'),
              ),
            ),
            onSubmitted: _isProcessing
                ? null
                : (_) => _focusNodeSku.requestFocus(), // Pindah fokus ke SKU
          ),
        ),
      ),
    );
  }

  Widget _buildSkuInputCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: TextField(
            controller: _skuController,
            focusNode: _focusNodeSku, // FocusNode sudah terpasang
            enabled: !_isProcessing,
            decoration: InputDecoration(
              labelText: 'Masukkan atau Scan SKU',
              border: InputBorder.none,
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
                onPressed: _isProcessing
                    ? null
                    : () => _showScannerDialog(scanMode: 'sku'),
              ),
            ),
            onSubmitted: _isProcessing ? null : _processScannedSku,
          ),
        ),
      ),
    );
  }

  Widget _buildItemTableView(PicklistTask task) {
    final sortedItems = List<PickItem>.from(task.items);
    sortedItems.sort((a, b) {
      final isACompleted = a.qtyScanChecker >= a.qty;
      final isBCompleted = b.qtyScanChecker >= b.qty;
      if (isACompleted && !isBCompleted) return 1;
      if (!isACompleted && isBCompleted) return -1;
      final lokasiA = a.lokasi ?? a.sku;
      final lokasiB = b.lokasi ?? b.sku;
      return lokasiA.compareTo(lokasiB);
    });

    final allRows = sortedItems.map((item) {
      final bool isCompleted = item.qtyScanChecker >= item.qty;
      final packingDetailsForItem = item.scannedPackingDetails;
      final uniquePackingNumbers = <String>{};
      for (var detail in packingDetailsForItem) {
        uniquePackingNumbers.add(detail.packingNumber);
      }
      final String displayPackingNumbers = uniquePackingNumbers.join('\n');

      return DataRow(
        color: WidgetStateProperty.resolveWith<Color?>(
          (states) => isCompleted ? Colors.green.shade50 : null,
        ),
        cells: [
          DataCell(
            Text(displayPackingNumbers.isEmpty ? '-' : displayPackingNumbers),
          ),

          DataCell(Text(item.sku)),
          DataCell(Text(item.description)),
          DataCell(Text(item.variation)),
          DataCell(Text(item.qty.toString())),
          DataCell(Text(item.qtyScan.toString())),
          DataCell(
            Text(
              item.qtyScanChecker.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          dataRowMaxHeight: double.infinity,
          columns: const [
            DataColumn(label: Text('No Packing')),
            DataColumn(label: Text('SKU')),
            DataColumn(label: Text('Deskripsi')),
            DataColumn(label: Text('Variasi')),
            DataColumn(label: Text('Qty')),
            DataColumn(label: Text('Scan Picker')),
            DataColumn(label: Text('Scan Anda')),
          ],
          rows: allRows,
        ),
      ),
    );
  }
}
