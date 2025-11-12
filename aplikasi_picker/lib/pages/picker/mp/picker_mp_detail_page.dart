import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import '../../../models/pick_item_model.dart';

class PickerMPDetailPage extends StatefulWidget {
  final String initialPickId; // Diubah
  const PickerMPDetailPage({super.key, required this.initialPickId});

  @override
  State<PickerMPDetailPage> createState() => _PickerMPDetailPageState();
}

class _PickerMPDetailPageState extends State<PickerMPDetailPage> {
  final _skuController = TextEditingController();
  final _focusNode = FocusNode();
  late String _selectedPickId;
  Color _feedbackIndicatorColor = Colors.transparent;
  bool _isScannerVisible = false;
  final _scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    _selectedPickId = widget.initialPickId;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focusNode.requestFocus(),
    );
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
    if (_isScannerVisible) setState(() => _isScannerVisible = false);

    final picklistProvider = Provider.of<PicklistProvider>(
      context,
      listen: false,
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Validasi kuantitas di sisi aplikasi
    try {
      final task = picklistProvider.getTaskByPickId(_selectedPickId);
      final item = task.items.firstWhere((i) => i.sku == scannedSku);
      if (item.qtyScan >= item.qty) {
        _showErrorDialog(
          'Kuantitas Terpenuhi',
          'SKU $scannedSku sudah selesai di-scan.',
        );
        _skuController.clear();
        _focusNode.requestFocus();
        return;
      }
    } catch (e) {
      // Error akan ditangani di bawah jika SKU tidak ditemukan
    }

    try {
      // Panggil provider dengan pick_id
      picklistProvider.updateScannedQuantity(
        _selectedPickId, // Kirim pick_id sebagai identifier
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

  @override
  Widget build(BuildContext context) {
    final picklistProvider = context.watch<PicklistProvider>();
    final task = picklistProvider.getTaskByPickId(_selectedPickId);

    return Scaffold(
      appBar: AppBar(
        title: Text('Picking: ${task.pickId}'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildInfoSection(task),
          _buildSkuInputCard(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 5,
            color: _feedbackIndicatorColor,
          ),
          if (_isScannerVisible) _buildScannerView(),
          Expanded(child: _buildItemTableView(task)),
        ],
      ),
    );
  }

  Widget _buildInfoSection(PicklistTask task) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Card(
        elevation: 2,
        child: ListTile(
          title: const Text("ID Picklist"),
          subtitle: Text(
            task.pickId,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _skuController,
                  focusNode: _focusNode,
                  decoration: const InputDecoration(
                    labelText: 'Scan atau Masukkan SKU',
                    border: InputBorder.none,
                  ),
                  onSubmitted: _processScannedSku,
                ),
              ),
              IconButton(
                icon: Icon(
                  _isScannerVisible ? Icons.close : Icons.qr_code_scanner,
                  color: Colors.deepPurple,
                ),
                onPressed: () =>
                    setState(() => _isScannerVisible = !_isScannerVisible),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScannerView() {
    return Container(
      height: 250,
      margin: const EdgeInsets.all(8.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: MobileScanner(
          controller: _scannerController,
          onDetect: (capture) {
            final String? code = capture.barcodes.first.rawValue;
            if (code != null) _processScannedSku(code);
          },
        ),
      ),
    );
  }

  Widget _buildItemTableView(PicklistTask task) {
    final sortedItems = List<PickItem>.from(task.items);
    sortedItems.sort((a, b) {
      final isACompleted = a.qtyScan >= a.qty;
      final isBCompleted = b.qtyScan >= b.qty;
      if (isACompleted && !isBCompleted) return 1;
      if (!isACompleted && isBCompleted) return -1;
      return a.lokasi.compareTo(b.lokasi);
    });

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('SKU')),
            DataColumn(label: Text('Deskripsi')),
            DataColumn(label: Text('Variasi')),
            DataColumn(label: Text('Lokasi')),
            DataColumn(label: Text('QTY')),
            DataColumn(label: Text('QTY Scan')),
          ],
          rows: sortedItems.map((item) {
            final isRowCompleted = item.qtyScan >= item.qty;
            return DataRow(
              color: WidgetStateProperty.resolveWith<Color?>(
                (states) => isRowCompleted ? Colors.green.shade50 : null,
              ),
              cells: [
                DataCell(Text(item.sku)),
                DataCell(Text(item.description)),
                DataCell(Text(item.variation)),
                DataCell(Text(item.lokasi)),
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
