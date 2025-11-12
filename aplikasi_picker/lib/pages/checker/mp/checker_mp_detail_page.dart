import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../auth_provider.dart';
import '../../../picklist_provider.dart';
import '../../../models/pick_item_model.dart';

class CheckerMPDetailPage extends StatefulWidget {
  final String initialPickId; // Menerima PickID
  const CheckerMPDetailPage({super.key, required this.initialPickId});

  @override
  State<CheckerMPDetailPage> createState() => _CheckerMPDetailPageState();
}

class _CheckerMPDetailPageState extends State<CheckerMPDetailPage> {
  final _skuController = TextEditingController();
  final _focusNodeSku = FocusNode();

  final _noResiController = TextEditingController(); // Controller untuk filter
  final _focusNodeResi = FocusNode();

  late String _selectedPickId;
  String _resiFilter = ''; // State untuk menyimpan filter No. Resi

  Color _feedbackIndicatorColor = Colors.transparent;
  bool _isScannerVisible = false;
  final _scannerController = MobileScannerController();
  String? _activeScannerFor; // 'resi' atau 'sku'

  @override
  void initState() {
    super.initState();
    _selectedPickId = widget.initialPickId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodeResi.requestFocus(); // Fokus ke No. Resi dulu
    });
  }

  @override
  void dispose() {
    _skuController.dispose();
    _focusNodeSku.dispose();
    _noResiController.dispose();
    _focusNodeResi.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _applyResiFilter(String noResi) {
    if (noResi.isNotEmpty) {
      final provider = Provider.of<PicklistProvider>(context, listen: false);
      final task = provider.getTaskByPickId(_selectedPickId);
      bool resiExists = task.items.any((item) => item.receiptNumber == noResi);

      if (!resiExists) {
        _showErrorDialog(
          "No. Resi Tidak Ditemukan",
          "No. Resi '$noResi' tidak ada dalam ID Picklist ini.",
        );
        _noResiController.text = _resiFilter;
        return;
      }
    }

    setState(() {
      _resiFilter = noResi;
      _noResiController.text = noResi;
    });
    _focusNodeSku.requestFocus();
  }

  void _processScannedSku(String scannedSku) {
    if (scannedSku.isEmpty) return;
    if (_isScannerVisible) setState(() => _isScannerVisible = false);

    if (_resiFilter.isEmpty) {
      _showErrorDialog(
        "No. Resi Kosong",
        "Harap isi atau scan No. Resi terlebih dahulu untuk memulai cek.",
      );
      _focusNodeResi.requestFocus();
      return;
    }

    final picklistProvider = Provider.of<PicklistProvider>(
      context,
      listen: false,
    );
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    try {
      final task = picklistProvider.getTaskByPickId(_selectedPickId);
      bool qtyMet = false;
      final filteredItems = task.items.where(
        (item) => item.receiptNumber == _resiFilter,
      );

      for (var item in filteredItems) {
        if (item.isBundle) {
          for (var component in item.components) {
            if (component.componentSku == scannedSku) {
              final int qtyNeeded = component.qtyInBundle * item.qty;
              if (component.qtyScanChecker >= qtyNeeded) qtyMet = true;
              break;
            }
          }
        } else if (item.sku == scannedSku) {
          if (item.qtyScanChecker >= item.qty) qtyMet = true;
          break;
        }
        if (qtyMet) break;
      }

      if (qtyMet) {
        _showErrorDialog(
          "Kuantitas Terpenuhi",
          "SKU $scannedSku sudah selesai di-cek untuk No. Resi ini.",
        );
        _skuController.clear();
        _focusNodeSku.requestFocus();
        return;
      }
    } catch (e) {
      /* Error akan ditangani di bawah */
    }

    try {
      picklistProvider.updateCheckedQuantity(
        _resiFilter,
        scannedSku,
        authProvider.user!.accountId,
        authProvider.user!.division,
        noPacking: '',
      );
      _showFeedback(isSuccess: true);
    } catch (e) {
      _showFeedback(isSuccess: false);
      _showErrorDialog('SKU Salah', e.toString().replaceAll("Exception: ", ""));
    }
    _skuController.clear();
    _focusNodeSku.requestFocus();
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
        title: Text('Checking MP: ${task.pickId}'),
        backgroundColor: Colors.teal,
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
      child: Column(
        children: [
          Card(
            elevation: 2,
            child: ListTile(
              title: const Text("ID Picklist"),
              subtitle: Text(
                task.pickId,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: TextField(
                controller: _noResiController,
                focusNode: _focusNodeResi,
                decoration: InputDecoration(
                  labelText: 'Filter berdasarkan No. Resi',
                  hintText: 'Kosongkan untuk melihat semua...',
                  border: InputBorder.none,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
                    onPressed: () {
                      setState(() {
                        _isScannerVisible = true;
                        _activeScannerFor = 'resi';
                      });
                    },
                  ),
                ),
                onSubmitted: _applyResiFilter,
              ),
            ),
          ),
        ],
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
                  focusNode: _focusNodeSku,
                  decoration: const InputDecoration(
                    labelText: 'Masukkan atau Scan SKU',
                    border: InputBorder.none,
                  ),
                  onSubmitted: _processScannedSku,
                ),
              ),
              IconButton(
                icon: Icon(
                  _isScannerVisible ? Icons.close : Icons.qr_code_scanner,
                  color: Colors.teal,
                ),
                tooltip: 'Buka/Tutup Scanner',
                onPressed: () {
                  setState(() {
                    if (_isScannerVisible && _activeScannerFor == 'sku') {
                      _isScannerVisible = false;
                    } else {
                      _isScannerVisible = true;
                      _activeScannerFor = 'sku';
                    }
                  });
                },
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
        borderRadius: BorderRadius.circular(12.0),
        child: MobileScanner(
          controller: _scannerController,
          onDetect: (capture) {
            final String? code = capture.barcodes.first.rawValue;
            if (code != null) {
              if (_activeScannerFor == 'resi') {
                _applyResiFilter(code);
                _noResiController.text = code;
              } else if (_activeScannerFor == 'sku') {
                _processScannedSku(code);
              }
              setState(() => _isScannerVisible = false);
            }
          },
        ),
      ),
    );
  }

  // --- FUNGSI TABEL BARU DENGAN DATATABLE SESUAI PERMINTAAN ---
  Widget _buildItemTableView(PicklistTask task) {
    List<PickItem> itemsToDisplay;

    if (_resiFilter.isEmpty) {
      itemsToDisplay = List<PickItem>.from(task.items);
    } else {
      itemsToDisplay = task.items
          .where((item) => item.receiptNumber == _resiFilter)
          .toList();
    }

    if (itemsToDisplay.isEmpty) {
      return Center(
        child: Text(
          _resiFilter.isEmpty
              ? "Tampilkan semua item (total: ${task.items.length}).\nScan No. Resi untuk memfilter."
              : "Tidak ada item untuk No. Resi ini.",
        ),
      );
    }

    itemsToDisplay.sort((a, b) {
      bool isACompleted = a.isBundle
          ? (a.components.every(
              (c) => c.qtyScanChecker >= (c.qtyInBundle * a.qty),
            ))
          : (a.qtyScanChecker >= a.qty);
      bool isBCompleted = b.isBundle
          ? (b.components.every(
              (c) => c.qtyScanChecker >= (c.qtyInBundle * b.qty),
            ))
          : (b.qtyScanChecker >= b.qty);
      if (isACompleted && !isBCompleted) return 1;
      if (!isACompleted && isBCompleted) return -1;
      return a.lokasi.compareTo(b.lokasi);
    });

    final List<DataRow> allRows = [];

    for (final item in itemsToDisplay) {
      final bool isRowCompleted;
      if (item.isBundle) {
        isRowCompleted = item.components.every(
          (c) => c.qtyScanChecker >= (c.qtyInBundle * item.qty),
        );
      } else {
        isRowCompleted = item.qtyScanChecker >= item.qty;
      }

      allRows.add(
        DataRow(
          color: WidgetStateProperty.resolveWith<Color?>(
            (states) => isRowCompleted ? Colors.green.shade50 : null,
          ),
          cells: [
            // Kolom 1: Bundle SKU (Hanya diisi jika item adalah bundle)
            DataCell(
              Text(
                item.parent_sku ?? '',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),

            // Kolom 2: SKU (Bisa 1 item, bisa banyak komponen)
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: item.components
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4.0,
                              ),
                              child: Text(c.componentSku),
                            ),
                          )
                          .toList(),
                    )
                  : Text(item.sku),
            ),

            // Kolom 3: Deskripsi
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Text(
                            item.description,
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                        ), // Deskripsi Bundle
                        ...item.components
                            .map(
                              (c) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4.0,
                                ),
                                child: Text(c.description),
                              ),
                            )
                            .toList(), // Deskripsi Komponen
                      ],
                    )
                  : Text(item.description),
            ),

            // Kolom 4: Variasi
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Text(
                            item.variation,
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                        ), // Variasi Bundle
                        ...item.components
                            .map(
                              (c) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4.0,
                                ),
                                child: Text(c.variation),
                              ),
                            )
                            .toList(), // Variasi Komponen
                      ],
                    )
                  : Text(item.variation),
            ),

            // Kolom 5: Lokasi
            DataCell(Text(item.lokasi)),

            // Kolom 6: Qty Bundle
            DataCell(Text(item.qty.toString())),

            // Kolom 7: Qty Component
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: item.components
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4.0,
                              ),
                              child: Text(
                                (c.qtyInBundle * item.qty).toString(),
                              ),
                            ),
                          )
                          .toList(),
                    )
                  : Text(
                      item.qty.toString(),
                    ), // Sama dengan Qty jika bukan bundle
            ),

            // Kolom 8: Scan Picker
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: item.components
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4.0,
                              ),
                              child: Text(c.qtyScan.toString()),
                            ),
                          )
                          .toList(),
                    )
                  : Text(item.qtyScan.toString()),
            ),

            // Kolom 9: Scan Anda (Checker)
            DataCell(
              item.isBundle
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: item.components
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4.0,
                              ),
                              child: Text(
                                c.qtyScanChecker.toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    )
                  : Text(
                      item.qtyScanChecker.toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          dataRowMaxHeight:
              double.infinity, // <-- PENTING: Izinkan baris untuk berekspansi
          dataRowMinHeight: 48.0,
          columns: const [
            DataColumn(label: Text('Bundle SKU')),
            DataColumn(label: Text('SKU')),
            DataColumn(label: Text('Deskripsi')),
            DataColumn(label: Text('Variasi')),
            DataColumn(label: Text('Lokasi')),
            DataColumn(label: Text('Qty Bundle')),
            DataColumn(label: Text('Qty\nComponent')),
            DataColumn(label: Text('Scan Picker')),
            DataColumn(label: Text('Scan Anda')),
          ],
          rows: allRows,
        ),
      ),
    );
  }
}
