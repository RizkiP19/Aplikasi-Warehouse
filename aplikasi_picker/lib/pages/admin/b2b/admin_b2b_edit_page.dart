// --- admin_b2b_edit_page.dart ---

import 'dart:convert'; // Untuk debugging
import 'package:aplikasi_picker/models/pick_item_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../picklist_provider.dart';

class AdminB2BEditPage extends StatefulWidget {
  final PicklistTask taskToEdit;
  const AdminB2BEditPage({super.key, required this.taskToEdit});

  @override
  State<AdminB2BEditPage> createState() => _AdminB2BEditPageState();
}

class _AdminB2BEditPageState extends State<AdminB2BEditPage> {
  bool _isSaving = false;

  // Controller untuk data Item (1 per item)
  final Map<int, TextEditingController> _skuControllers = {};
  final Map<int, TextEditingController> _descControllers = {};
  final Map<int, TextEditingController> _variasiControllers = {};
  final Map<int, TextEditingController> _qtyControllers = {};
  final Map<int, TextEditingController> _qtyScanControllers = {};
  final Map<int, TextEditingController> _qtyScanCheckerControllers = {};

  // --- PERUBAHAN KEY CONTROLLER ---
  // Controller untuk data Packing (1 per No. Packing unik)
  // Key akan menggunakan format: "itemIndex_PackingNumber" (contoh: "0_P01", "0_P02")
  final Map<String, TextEditingController> _noPackingControllers = {};
  final Map<String, TextEditingController> _qtyPackingControllers = {};
  final Map<String, TextEditingController> _noCtnControllers = {};
  // --------------------------------

  // Map untuk menyimpan data agregasi asli, agar tahu controllernya
  final Map<int, Map<String, int>> _aggregatedPackingMaps = {};

  @override
  void initState() {
    super.initState();
    _initializeControllers(widget.taskToEdit);
  }

  @override
  void dispose() {
    // Gunakan for-loop (best practice)
    for (var controller in _skuControllers.values) {
      controller.dispose();
    }
    for (var controller in _descControllers.values) {
      controller.dispose();
    }
    for (var controller in _variasiControllers.values) {
      controller.dispose();
    }
    for (var controller in _qtyControllers.values) {
      controller.dispose();
    }
    for (var controller in _qtyScanControllers.values) {
      controller.dispose();
    }
    for (var controller in _qtyScanCheckerControllers.values) {
      controller.dispose();
    }
    for (var controller in _noPackingControllers.values) {
      controller.dispose();
    }
    for (var controller in _qtyPackingControllers.values) {
      controller.dispose();
    }
    for (var controller in _noCtnControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Inisialisasi semua controller
  void _initializeControllers(PicklistTask task) {
    // Bersihkan semua controller
    _skuControllers.clear();
    _descControllers.clear();
    _variasiControllers.clear();
    _qtyControllers.clear();
    _qtyScanControllers.clear();
    _qtyScanCheckerControllers.clear();
    _noPackingControllers.clear();
    _qtyPackingControllers.clear();
    _noCtnControllers.clear();
    _aggregatedPackingMaps.clear(); // Bersihkan map agregasi

    // Buat map No. Packing -> No. CTN untuk lookup
    final Map<String, String> packingToCartonMap = {};
    task.packingAssociations.forEach((cartonNumber, packingNumbers) {
      for (var packingNumber in packingNumbers) {
        packingToCartonMap[packingNumber] = cartonNumber;
      }
    });

    // Loop untuk setiap ITEM
    for (int i = 0; i < task.items.length; i++) {
      final item = task.items[i];

      // Inisialisasi controller data item
      _skuControllers[i] = TextEditingController(text: item.sku);
      _descControllers[i] = TextEditingController(text: item.description);
      _variasiControllers[i] = TextEditingController(text: item.variation);
      _qtyControllers[i] = TextEditingController(text: item.qty.toString());
      _qtyScanControllers[i] = TextEditingController(
        text: item.qtyScan.toString(),
      );
      _qtyScanCheckerControllers[i] = TextEditingController(
        text: item.qtyScanChecker.toString(),
      );

      // --- LOGIKA AGREGASI BARU ---
      // 1. Agregasi QTY berdasarkan No. Packing
      final Map<String, int> packingQtyMap = {};
      for (final detail in item.scannedPackingDetails) {
        final packingNumber = detail.packingNumber;
        final qty = detail.packedQty;
        // Jumlahkan QTY untuk No. Packing yang sama
        packingQtyMap[packingNumber] =
            (packingQtyMap[packingNumber] ?? 0) + qty;
      }

      // Simpan map ini untuk digunakan di build() dan save()
      _aggregatedPackingMaps[i] = packingQtyMap;

      // 2. Loop map yang sudah diagregasi untuk buat controller
      for (final entry in packingQtyMap.entries) {
        final packingNumber = entry.key;
        final totalQty = entry.value;

        // Buat key unik: "itemIndex_PackingNumber"
        final key = "${i}_${packingNumber}";

        // Inisialisasi controller packing
        _noPackingControllers[key] = TextEditingController(text: packingNumber);
        _qtyPackingControllers[key] = TextEditingController(
          text: totalQty.toString(),
        );

        final carton = packingToCartonMap[packingNumber] ?? '-';
        _noCtnControllers[key] = TextEditingController(text: carton);
      }
      // --- AKHIR LOGIKA BARU ---
    }
  }

  /// Simpan perubahan
  Future<void> _saveEdit() async {
    setState(() {
      _isSaving = true;
    });

    final provider = context.read<PicklistProvider>();
    final task = widget.taskToEdit;

    List<Map<String, dynamic>> updatedItemsData = [];

    // Loop untuk setiap ITEM
    for (int i = 0; i < task.items.length; i++) {
      final originalItem = task.items[i];

      // Ambil map agregasi yang sudah kita simpan
      final packingQtyMap = _aggregatedPackingMaps[i] ?? {};

      List<Map<String, dynamic>> updatedPackingData = [];

      // Loop berdasarkan map agregasi
      for (final originalPackingNumber in packingQtyMap.keys) {
        final key = "${i}_${originalPackingNumber}";

        // Ambil nilai QTY asli dari map (untuk fallback jika parse gagal)
        final originalAggregatedQty = packingQtyMap[originalPackingNumber] ?? 0;

        updatedPackingData.add({
          // Kirim No. Packing *asli* sebagai referensi
          'original_no_packing': originalPackingNumber,

          // Kirim data baru dari TextFields
          'new_no_packing':
              _noPackingControllers[key]?.text ?? originalPackingNumber,
          'new_qty_packing':
              int.tryParse(_qtyPackingControllers[key]?.text ?? '') ??
              originalAggregatedQty,
          'new_no_ctn': _noCtnControllers[key]?.text ?? '',
        });
      }

      // Kumpulkan data item yang sudah diedit
      updatedItemsData.add({
        'original_sku': originalItem.sku,
        'new_sku': _skuControllers[i]?.text ?? originalItem.sku,
        'new_description':
            _descControllers[i]?.text ?? originalItem.description,
        'new_variation': _variasiControllers[i]?.text ?? originalItem.variation,
        'new_qty':
            int.tryParse(_qtyControllers[i]?.text ?? '') ?? originalItem.qty,
        'new_qty_scan':
            int.tryParse(_qtyScanControllers[i]?.text ?? '') ??
            originalItem.qtyScan,
        'new_qty_scan_checker':
            int.tryParse(_qtyScanCheckerControllers[i]?.text ?? '') ??
            originalItem.qtyScanChecker,

        // Sertakan list data packing yang sudah di-update
        'packing_data': updatedPackingData,
      });
    }

    // Gunakan jsonEncode untuk print, agar lebih mudah dibaca
    print("Data yang akan disimpan ke API:");
    print(jsonEncode(updatedItemsData)); // <-- Ini akan sangat membantu debug

    try {
      await provider.updateAdminTaskDetails(
        widget.taskToEdit.receiptNumber,
        updatedItemsData,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan berhasil disimpan!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Kembali & kirim sinyal sukses
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.taskToEdit;
    // (Build method AppBar dan layout body tidak berubah)
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit Data: ${task.pickId}'),
        backgroundColor: const Color(0xFF424242),
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Batal',
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
        ),
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Colors.white,
                ),
              ),
            ),
          if (!_isSaving)
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'Simpan',
              onPressed: _saveEdit,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInfoGrid(task),
            const SizedBox(height: 24),
            const Text(
              'Detail Barang & Packing',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            _buildItemTableView(task),
          ],
        ),
      ),
    );
  }

  // --- Widget Helper (Tidak Berubah) ---

  Widget _buildInfoGrid(PicklistTask selectedTask) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildInfoCard('ID Pick', selectedTask.pickId)),
            const SizedBox(width: 12),
            Expanded(
              child: _buildInfoCard('No. Pesanan', selectedTask.receiptNumber),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildInfoCard('Picker', selectedTask.pickerName ?? '-'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildInfoCard('Checker', selectedTask.checkerName ?? '-'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildInfoCard('Packer', selectedTask.packerName ?? '-'),
            ),
            const SizedBox(width: 12),
            const Expanded(child: SizedBox()),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard(String label, String value, {bool isStatus = false}) {
    Color valueColor = Colors.black87;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: valueColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  /// --- FUNGSI _buildItemTableView (DIMODIFIKASI UNTUK AGREGASI) ---
  Widget _buildItemTableView(PicklistTask task) {
    final List<DataRow> allRows = [];

    // Loop untuk setiap ITEM
    for (int i = 0; i < task.items.length; i++) {
      // Ambil controller item
      final skuController = _skuControllers[i];
      final descController = _descControllers[i];
      final variasiController = _variasiControllers[i];
      final qtyController = _qtyControllers[i];
      final qtyScanController = _qtyScanControllers[i];
      final qtyScanCheckerController = _qtyScanCheckerControllers[i];

      // --- PERUBAHAN BESAR DI SINI ---
      // Ambil map agregasi yang sudah kita simpan
      final packingQtyMap = _aggregatedPackingMaps[i] ?? {};

      List<Widget> noPackingFields = [];
      List<Widget> qtyPackingFields = [];
      List<Widget> noCtnFields = [];

      // Loop untuk setiap PACKING NUMBER UNIK (dari map)
      for (final packingNumber in packingQtyMap.keys) {
        final key = "${i}_${packingNumber}";

        // Ambil controller packing
        final noPackingCtrl = _noPackingControllers[key];
        final qtyPackingCtrl = _qtyPackingControllers[key];
        final noCtnCtrl = _noCtnControllers[key];

        // Tambahkan padding agar tidak terlalu mepet
        final fieldPadding = const EdgeInsets.symmetric(vertical: 2.0);

        if (noPackingCtrl != null) {
          noPackingFields.add(
            Padding(
              padding: fieldPadding,
              child: TextFormField(
                controller: noPackingCtrl,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(isDense: true),
              ),
            ),
          );
        }
        if (qtyPackingCtrl != null) {
          qtyPackingFields.add(
            Padding(
              padding: fieldPadding,
              child: TextFormField(
                controller: qtyPackingCtrl,
                style: const TextStyle(fontSize: 14),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
              ),
            ),
          );
        }
        if (noCtnCtrl != null) {
          noCtnFields.add(
            Padding(
              padding: fieldPadding,
              child: TextFormField(
                controller: noCtnCtrl,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(isDense: true),
              ),
            ),
          );
        }
      }

      // Helper untuk membuat DataCell yang berisi Column
      DataCell buildPackingCell(List<Widget> fields) {
        return DataCell(
          Padding(
            // Beri padding vertikal di dalam sel
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: fields.isEmpty
                ? const Text('-')
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: fields,
                  ),
          ),
        );
      }
      // --- AKHIR PERUBAHAN ---

      allRows.add(
        DataRow(
          cells: [
            // DataCell Item (tetap sama)
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: skuController,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: descController,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: variasiController,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: qtyController,
                  style: const TextStyle(fontSize: 14),
                  keyboardType: TextInputType.number,
                ),
              ),
            ),
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: qtyScanController,
                  style: const TextStyle(fontSize: 14, color: Colors.blue),
                  keyboardType: TextInputType.number,
                ),
              ),
            ),
            DataCell(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: TextFormField(
                  controller: qtyScanCheckerController,
                  style: const TextStyle(fontSize: 14, color: Colors.teal),
                  keyboardType: TextInputType.number,
                ),
              ),
            ),

            // --- DataCell Packing (sekarang berisi Column) ---
            buildPackingCell(noPackingFields),
            buildPackingCell(qtyPackingFields),
            buildPackingCell(noCtnFields),
            // -----------------------------------------------
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 20,
        dataRowMaxHeight: double.infinity, // Izinkan baris jadi tinggi
        dataRowMinHeight: 60.0, // Beri tinggi minimal
        columns: const [
          DataColumn(label: Text('SKU')),
          DataColumn(label: Text('Deskripsi')),
          DataColumn(label: Text('Variasi')),
          DataColumn(label: Text('QTY')),
          DataColumn(label: Text('QTY Picker')),
          DataColumn(label: Text('QTY Checker')),
          DataColumn(label: Text('No. Packing')),
          DataColumn(label: Text('QTY Packing')),
          DataColumn(label: Text('No. CTN')),
        ],
        rows: allRows,
      ),
    );
  }
}
