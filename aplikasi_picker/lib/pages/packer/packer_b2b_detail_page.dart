import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:mobile_scanner/mobile_scanner.dart';

// Sesuaikan path jika berbeda
import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import '../../../models/pick_item_model.dart';

// Helper class (Tidak berubah)
class PackingDisplayItem {
  final String packingNumber;
  final String? cartonNumber;
  PackingDisplayItem({required this.packingNumber, this.cartonNumber});
}

class PackerB2BDetailPage extends StatefulWidget {
  final String initialReceiptNumber;
  const PackerB2BDetailPage({super.key, required this.initialReceiptNumber});

  @override
  State<PackerB2BDetailPage> createState() => _PackerB2BDetailPageState();
}

class _PackerB2BDetailPageState extends State<PackerB2BDetailPage> {
  final _cartonNumberController = TextEditingController();
  final _packingNumberController = TextEditingController();
  final _focusPackingNode = FocusNode();
  Color _feedbackIndicatorColor = Colors.transparent;
  final _scannerController = MobileScannerController();
  bool _isProcessing = false; // Flag proses
  Timer? _pollingTimer; // Timer polling

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshDetailData(); // Muat data awal
      _startPolling(); // Mulai polling
    });
  }

  /// Memulai polling otomatis
  void _startPolling() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isLoggedIn) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      // Hanya refresh jika widget masih ada dan tidak sedang proses scan/submit
      if (mounted && !_isProcessing) {
        _refreshDetailData();
      }
    });
  }

  /// Memanggil fungsi refresh dari provider (gunakan refreshTaskDetail biasa)
  Future<void> _refreshDetailData() async {
    if (_isProcessing) return; // Jangan refresh jika sedang proses
    final provider = context.read<PicklistProvider>();
    final authProvider = context.read<AuthProvider>();
    if (!authProvider.isLoggedIn) return;
    try {
      // Gunakan refreshTaskDetail (untuk Admin/Packer)
      await provider.refreshTaskDetail(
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
    _pollingTimer?.cancel(); // Hentikan timer
    _cartonNumberController.dispose();
    _packingNumberController.dispose();
    _focusPackingNode.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  /// Memproses No. Packing yang di-scan atau di-input (Optimistic UI)
  void _processScannedPacking(String scannedPackingNumber) {
    if (_isProcessing || scannedPackingNumber.isEmpty) return;

    final currentCartonNumber = _cartonNumberController.text;
    if (currentCartonNumber.isEmpty) {
      _showErrorDialog(
        "No. CTN Kosong",
        "Harap isi atau scan No. CTN terlebih dahulu.",
      );
      return;
    }

    // Tidak perlu setState loading karena update lokal cepat

    final picklistProvider = Provider.of<PicklistProvider>(
      context,
      listen: false,
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Validasi No Packing (Unassigned)
    try {
      final task = picklistProvider.getTaskByReceipt(
        widget.initialReceiptNumber,
      );
      // Cek task null atau dummy
      if (task == null || task.pickId == 'Memuat...') {
        throw Exception('Task tidak ditemukan atau belum dimuat.');
      }
      if (!task.unassignedPackingNumbers.contains(scannedPackingNumber)) {
        String existingCarton = "tidak diketahui";
        task.packingAssociations.forEach((carton, packings) {
          if (packings.contains(scannedPackingNumber)) {
            existingCarton = carton;
          }
        });
        throw Exception(
          'No. Packing "$scannedPackingNumber" sudah berada di dalam karton: $existingCarton.',
        );
      }
    } catch (e) {
      _showErrorDialog(
        'Validasi Gagal',
        e.toString().replaceAll("Exception: ", ""),
      );
      _packingNumberController.clear();
      _focusPackingNode.requestFocus();
      return; // Hentikan jika validasi gagal
    }

    // Panggil provider (Update lokal & panggil API di background)
    try {
      picklistProvider.associateCartonAndPacking(
        widget.initialReceiptNumber,
        currentCartonNumber,
        scannedPackingNumber,
        authProvider.user!.accountId,
        authProvider.user!.division,
      );
      _showFeedback(isSuccess: true); // Tampilkan feedback sukses segera

      // --- REFRESH OTOMATIS DIHAPUS ---
    } catch (e) {
      _showFeedback(isSuccess: false);
      _showErrorDialog(
        'Error Update',
        e.toString().replaceAll("Exception: ", ""),
      );
      // Pertimbangkan rollback state lokal jika API gagal
    } finally {
      if (mounted) {
        _packingNumberController.clear();
        _focusPackingNode.requestFocus();
        // Tidak perlu setState isProcessing = false jika tidak diset true di awal
      }
    }
  }

  void _showFeedback({required bool isSuccess}) {
    if (!mounted) return;
    setState(() {
      _feedbackIndicatorColor = isSuccess ? Colors.green : Colors.red;
    });
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _feedbackIndicatorColor = Colors.transparent);
    });
  }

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

  Future<void> _showScannerDialog({required String scanMode}) async {
    if (_isProcessing) return; // Jangan buka jika sedang proses
    await _scannerController.start();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(scanMode == 'carton' ? "Scan No. CTN" : "Scan No. Packing"),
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
                if (scanMode == 'carton') {
                  _cartonNumberController.text = code;
                  _focusPackingNode.requestFocus();
                } else if (scanMode == 'packing') {
                  _packingNumberController.text = code;
                  _processScannedPacking(code); // Panggil proses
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
      // Kembalikan fokus
      if (scanMode == 'carton')
        _focusPackingNode.requestFocus();
      else
        _focusPackingNode.requestFocus();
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
          backgroundColor: Colors.orange,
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
        title: Text('Packing B2B: ${task.pickId}'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: const [], // <-- HAPUS TOMBOL REFRESH DARI SINI
      ),
      body: Column(
        children: [
          _buildInfoIdPickSection(task),
          _buildInfoNoPesananSection(task),
          _buildCartonInputCard(),
          _buildPackingInputCard(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 5,
            color: _feedbackIndicatorColor,
          ),
          // Tampilkan loading indicator jika sedang fetch list atau proses scan
          if (_isProcessing || picklistProvider.isLoading)
            const LinearProgressIndicator(),
          Expanded(child: _buildItemTableView(task)),
        ],
      ),
    );
  }

  // --- Widget Build Info Sections (Tidak Berubah) ---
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

  // --- Widget Build Input Cards (Tambahkan Disable saat Processing) ---
  Widget _buildCartonInputCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: TextField(
            controller: _cartonNumberController,
            enabled: !_isProcessing, // Disable saat proses
            decoration: InputDecoration(
              labelText: 'Masukkan atau Scan No. CTN',
              border: InputBorder.none,
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.orange),
                onPressed: _isProcessing
                    ? null
                    : () => _showScannerDialog(scanMode: 'carton'),
              ),
            ),
            onSubmitted: _isProcessing
                ? null
                : (_) => _focusPackingNode.requestFocus(),
          ),
        ),
      ),
    );
  }

  Widget _buildPackingInputCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: TextField(
            controller: _packingNumberController,
            focusNode: _focusPackingNode,
            enabled: !_isProcessing, // Disable saat proses
            decoration: InputDecoration(
              labelText: 'Masukkan atau Scan No. Packing',
              border: InputBorder.none,
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.orange),
                onPressed: _isProcessing
                    ? null
                    : () => _showScannerDialog(scanMode: 'packing'),
              ),
            ),
            onSubmitted: _isProcessing ? null : _processScannedPacking,
          ),
        ),
      ),
    );
  }

  /// --- TAMPILAN TABEL (Tidak berubah) ---
  Widget _buildItemTableView(PicklistTask task) {
    final List<PackingDisplayItem> displayList = [];
    task.packingAssociations.forEach((cartonNumber, packingNumbers) {
      for (var packingNumber in packingNumbers) {
        displayList.add(
          PackingDisplayItem(
            packingNumber: packingNumber,
            cartonNumber: cartonNumber,
          ),
        );
      }
    });
    for (var packingNumber in task.unassignedPackingNumbers) {
      displayList.add(
        PackingDisplayItem(packingNumber: packingNumber, cartonNumber: null),
      );
    }
    if (displayList.isEmpty) {
      return const Center(child: Text("Belum ada No. Packing dari Checker."));
    }
    displayList.sort((a, b) {
      if (a.cartonNumber == null && b.cartonNumber != null) return -1;
      if (a.cartonNumber != null && b.cartonNumber == null) return 1;
      return a.packingNumber.compareTo(b.packingNumber);
    });
    final allRows = displayList.map((item) {
      final bool isCompleted =
          item.cartonNumber != null && item.cartonNumber!.isNotEmpty;
      return DataRow(
        color: WidgetStateProperty.resolveWith<Color?>(
          (states) => isCompleted ? Colors.green.shade50 : null,
        ),
        cells: [
          DataCell(Text(item.packingNumber)),
          DataCell(
            Text(
              item.cartonNumber ?? '-',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }).toList();
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('No. Packing')),
            DataColumn(label: Text('No. CTN')),
          ],
          rows: allRows,
        ),
      ),
    );
  }
} // Akhir State Class
