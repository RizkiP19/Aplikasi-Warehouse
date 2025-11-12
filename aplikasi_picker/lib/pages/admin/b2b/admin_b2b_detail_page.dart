// Import halaman edit yang baru
import 'package:aplikasi_picker/pages/admin/b2b/admin_b2b_edit_page.dart'; // <-- SESUAIKAN PATH INI
import 'package:aplikasi_picker/models/pick_item_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../picklist_provider.dart'; // Sesuaikan path

class AdminB2BDetailPage extends StatefulWidget {
  final String initialReceiptNumber;
  const AdminB2BDetailPage({super.key, required this.initialReceiptNumber});

  @override
  State<AdminB2BDetailPage> createState() => _AdminB2BDetailPageState();
}

class _AdminB2BDetailPageState extends State<AdminB2BDetailPage> {
  // Hanya state loading yang kita perlukan
  bool _isPageLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  // Hapus semua controller dan fungsi dispose

  Future<void> _fetchData() async {
    setState(() => _isPageLoading = true);
    final provider = context.read<PicklistProvider>();
    try {
      // Fungsi fetch data tetap sama
      await provider.refreshTaskDetail(widget.initialReceiptNumber, "B2B");
    } catch (e) {
      debugPrint("Gagal fetch detail: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memuat data: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isPageLoading = false);
      }
    }
  }

  // Hapus _initializeControllers()
  // Hapus _cancelEdit()
  // Hapus _saveEdit()

  @override
  Widget build(BuildContext context) {
    if (_isPageLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Memuat Detail...')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final provider = context.watch<PicklistProvider>();
    final task = provider.getTaskByReceipt(widget.initialReceiptNumber);

    if (task == null || task.pickId == 'Memuat...') {
      return Scaffold(
        appBar: AppBar(title: const Text('Error')),
        body: const Center(child: Text('Data detail tidak ditemukan.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Detail Admin B2B: ${task.pickId}'),
        backgroundColor: const Color(0xFF424242),
        foregroundColor: Colors.white,
        actions: [
          // --- INI BAGIAN YANG DIUBAH ---
          // Hanya ada satu tombol: Edit
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit Data',
            onPressed: () async {
              // 'task' adalah data dari provider
              final bool? berhasilEdit = await Navigator.push(
                context,
                MaterialPageRoute(
                  // Pindah ke halaman edit baru & kirim data
                  builder: (context) => AdminB2BEditPage(taskToEdit: task),
                ),
              );

              // Jika kita kembali dan hasilnya 'true' (sukses)
              if (berhasilEdit == true && mounted) {
                // Muat ulang data di halaman ini
                _fetchData();
              }
            },
          ),
          // -----------------------------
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
            _buildItemTableView(task), // Fungsi ini juga disederhanakan
          ],
        ),
      ),
    );
  }

  Widget _buildInfoGrid(PicklistTask selectedTask) {
    // Fungsi ini tidak berubah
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
    // Fungsi ini tidak berubah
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

  /// --- FUNGSI _buildItemTableView (DISEDERHANAKAN JADI READ-ONLY) ---
  Widget _buildItemTableView(PicklistTask task) {
    final List<DataRow> allRows = [];
    final Map<String, String> packingToCartonMap = {};
    task.packingAssociations.forEach((cartonNumber, packingNumbers) {
      for (var packingNumber in packingNumbers) {
        packingToCartonMap[packingNumber] = cartonNumber;
      }
    });

    for (int i = 0; i < task.items.length; i++) {
      final item = task.items[i];

      // Hapus pengambilan controller

      // Logika agregasi packing (tetap sama)
      final Map<String, int> packingQtyMap = {};
      for (final detail in item.scannedPackingDetails) {
        final packingNumber = detail.packingNumber;
        final qty = detail.packedQty;
        packingQtyMap[packingNumber] =
            (packingQtyMap[packingNumber] ?? 0) + qty;
      }

      allRows.add(
        DataRow(
          // Hapus: color: _isEditing...
          cells: [
            // --- KEMBALIKAN SEMUA JADI Text() ---
            DataCell(Text(item.sku)),
            DataCell(Text(item.description)),
            DataCell(Text(item.variation)),
            DataCell(Text(item.qty.toString())),
            DataCell(
              Text(
                item.qtyScan.toString(),
                style: const TextStyle(color: Colors.blue),
              ),
            ),
            DataCell(
              Text(
                item.qtyScanChecker.toString(),
                style: const TextStyle(color: Colors.teal),
              ),
            ),

            // --- Packing Details (Ini sudah read-only, jadi biarkan) ---
            DataCell(
              packingQtyMap.isEmpty
                  ? const Text('-')
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: packingQtyMap.keys
                          .map((pn) => Text(pn))
                          .toList(),
                    ),
            ),
            DataCell(
              packingQtyMap.isEmpty
                  ? const Text('-')
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: packingQtyMap.values
                          .map((qty) => Text(qty.toString()))
                          .toList(),
                    ),
            ),
            DataCell(
              packingQtyMap.isEmpty
                  ? const Text('-')
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: packingQtyMap.keys
                          .map((pn) => Text(packingToCartonMap[pn] ?? '-'))
                          .toList(),
                    ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 20,
        dataRowMaxHeight: double.infinity,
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
