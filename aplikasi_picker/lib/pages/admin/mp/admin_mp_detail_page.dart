import 'package:aplikasi_picker/models/pick_item_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../picklist_provider.dart'; // Sesuaikan path jika perlu

// Helper classes untuk menstrukturkan data tampilan bundle
class BundleHeader {
  final String bundleSku;
  final List<PickItem> components;
  BundleHeader({required this.bundleSku, required this.components});
}

class DisplayRow {
  final BundleHeader? bundleHeader;
  final PickItem? pickItem;
  final bool isBundleHeader;
  DisplayRow({this.bundleHeader, this.pickItem})
    : isBundleHeader = bundleHeader != null;
}

class AdminMPDetailPage extends StatefulWidget {
  final String initialReceiptNumber;
  const AdminMPDetailPage({super.key, required this.initialReceiptNumber});

  @override
  State<AdminMPDetailPage> createState() => _AdminMPDetailPageState();
}

class _AdminMPDetailPageState extends State<AdminMPDetailPage> {
  late String _selectedReceiptNumber;

  @override
  void initState() {
    super.initState();
    _selectedReceiptNumber = widget.initialReceiptNumber;
  }

  String _calculateDuration(PickItem item) {
    if (item.firstScanTime == null || item.lastScanTime == null) {
      return '-';
    }
    if (item.lastScanTime!.isAfter(item.firstScanTime!)) {
      final duration = item.lastScanTime!.difference(item.firstScanTime!);
      final minutes = duration.inMinutes;
      final seconds = duration.inSeconds % 60;
      return "${minutes}m ${seconds}d";
    }
    return '0m 0d';
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<PicklistProvider>(context);
    final task = provider.getTaskByReceipt(_selectedReceiptNumber);
    final allTasks = provider.tasks;

    // --- Logika untuk memproses dan mengelompokkan data ---
    final List<DisplayRow> displayRows = [];
    final Map<String, List<PickItem>> itemsByBundle = {};
    final List<PickItem> regularItems = [];

    for (final item in task.items) {
      if (item.bundleSku != null && item.bundleSku!.isNotEmpty) {
        itemsByBundle.putIfAbsent(item.bundleSku!, () => []).add(item);
      } else {
        regularItems.add(item);
      }
    }

    itemsByBundle.forEach((bundleSku, components) {
      displayRows.add(
        DisplayRow(
          bundleHeader: BundleHeader(
            bundleSku: bundleSku,
            components: components,
          ),
        ),
      );
      displayRows.addAll(components.map((item) => DisplayRow(pickItem: item)));
    });

    regularItems.sort((a, b) => a.lokasi.compareTo(b.lokasi));
    displayRows.addAll(regularItems.map((item) => DisplayRow(pickItem: item)));
    // --- Akhir Logika ---

    return Scaffold(
      appBar: AppBar(title: Text('Detail Admin MP: ${task.pickId}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInfoGrid(allTasks, task),
            const SizedBox(height: 24),
            const Text(
              'Detail Barang',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            _buildItemsDataTable(displayRows),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoGrid(
    List<PicklistTask> allTasks,
    PicklistTask selectedTask,
  ) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildInfoCard('ID Pick', selectedTask.pickId)),
            const SizedBox(width: 12),
            Expanded(
              child: _buildInfoCard(
                'Status',
                selectedTask.status,
                isStatus: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 4.0,
            ),
            child: DropdownButtonFormField<String>(
              initialValue: _selectedReceiptNumber,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'No. Resi',
                border: InputBorder.none,
              ),
              items: allTasks
                  .map(
                    (task) => DropdownMenuItem(
                      value: task.receiptNumber,
                      child: Text(task.receiptNumber),
                    ),
                  )
                  .toList(),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() => _selectedReceiptNumber = newValue);
                }
              },
            ),
          ),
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
        // Tidak ada info Packer untuk MP
      ],
    );
  }

  Widget _buildInfoCard(String label, String value, {bool isStatus = false}) {
    Color valueColor = Colors.black87;
    if (isStatus) {
      if (value == 'selesai') {
        valueColor = Colors.green;
      } else if (value == 'baru') {
        valueColor = Colors.blue;
      } else if (value == 'belum selesai' || value == 'diproses') {
        valueColor = Colors.orange;
      }
    }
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsDataTable(List<DisplayRow> rows) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('SKU')),
          DataColumn(label: Text('Deskripsi')),
          DataColumn(label: Text('Lokasi')),
          DataColumn(label: Text('Qty')),
          DataColumn(label: Text('Scan Picker')),
          DataColumn(label: Text('Scan Checker')),
          DataColumn(label: Text('Waktu (Durasi)')),
        ],
        rows: rows.map((displayRow) {
          if (displayRow.isBundleHeader) {
            final header = displayRow.bundleHeader!;
            return DataRow(
              color: WidgetStateProperty.all(Colors.blueGrey.shade50),
              cells: [
                DataCell(
                  Text(
                    header.bundleSku,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataCell(
                  Text(
                    '${header.components.length} Komponen',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                ),
                const DataCell(Text('')),
                const DataCell(Text('')),
                const DataCell(Text('')),
                const DataCell(Text('')),
                const DataCell(Text('')),
              ],
            );
          } else {
            final item = displayRow.pickItem!;
            bool isBundleChild =
                item.bundleSku != null && item.bundleSku!.isNotEmpty;
            return DataRow(
              cells: [
                DataCell(
                  Padding(
                    padding: EdgeInsets.only(left: isBundleChild ? 16.0 : 0),
                    child: Text(item.sku),
                  ),
                ),
                DataCell(Text(item.description)),
                DataCell(Text(item.lokasi)),
                DataCell(Text(item.qty.toString())),
                DataCell(Text(item.qtyScan.toString())),
                DataCell(Text(item.qtyScanChecker.toString())),
                DataCell(Text(_calculateDuration(item))),
              ],
            );
          }
        }).toList(),
      ),
    );
  }
}
