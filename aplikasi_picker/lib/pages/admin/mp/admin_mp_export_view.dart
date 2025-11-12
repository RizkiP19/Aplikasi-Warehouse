import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../picklist_provider.dart';

class AdminMPExportView extends StatefulWidget {
  const AdminMPExportView({super.key});
  @override
  State<AdminMPExportView> createState() => _AdminMPExportViewState();
}

class _AdminMPExportViewState extends State<AdminMPExportView> {
  bool _isLoading = false;
  DateTime? _startDate;
  DateTime? _endDate;

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
        } else {
          _endDate = DateTime(
            picked.year,
            picked.month,
            picked.day,
            23,
            59,
            59,
          );
        }
      });
    }
  }

  Future<void> _eksporData() async {
    if (_startDate == null || _endDate == null) {
      _showSnackbar('Harap pilih rentang tanggal.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      if (await Permission.storage.request().isGranted) {
        final provider = Provider.of<PicklistProvider>(context, listen: false);
        provider.filterTasksByDate(_startDate!);
        List<PicklistTask> tasksToExport = provider.tasks
            .where(
              (task) => task.createdAt.isBefore(
                _endDate!.add(const Duration(days: 1)),
              ),
            )
            .toList();
        List<List<dynamic>> rows = [];
        rows.add([
          'IDPick',
          'NoResi',
          'Status',
          'SKU',
          'Deskripsi',
          'Variasi',
          'Qty',
          'QtyScan',
          'QtyChecker',
          'Lokasi',
          'WaktuPick',
        ]);
        for (var task in tasksToExport) {
          for (var item in task.items) {
            rows.add([
              task.pickId,
              task.receiptNumber,
              task.status,
              item.sku,
              item.description,
              item.variation,
              item.qty,
              item.qtyScan,
              item.qtyScanChecker,
              item.lokasi,
              item.firstScanTime?.toIso8601String() ?? '',
            ]);
          }
        }
        if (rows.length <= 1) {
          _showSnackbar('Tidak ada data untuk diekspor.', isError: true);
        } else {
          String csv = const ListToCsvConverter().convert(rows);
          Directory? downloadsDir = await getExternalStorageDirectory();
          final String path =
              '${downloadsDir?.path}/laporan_MP_${DateFormat('yyyy-MM-dd').format(_startDate!)}_sd_${DateFormat('yyyy-MM-dd').format(_endDate!)}.csv';
          final File file = File(path);
          await file.writeAsString(csv);
          _showSnackbar('Data berhasil diekspor ke: $path');
        }
        provider.fetchAllTasks();
      } else {
        _showSnackbar('Izin penyimpanan ditolak.', isError: true);
      }
    } catch (e) {
      _showSnackbar('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateFormat formatter = DateFormat('dd MMMM yyyy');
    return Center(
      child: _isLoading
          ? const CircularProgressIndicator()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.file_download_outlined,
                    size: 80,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Ekspor Laporan MP',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pilih rentang tanggal picklist untuk diekspor.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _selectDate(context, true),
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          _startDate == null
                              ? 'Tanggal Mulai'
                              : formatter.format(_startDate!),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _selectDate(context, false),
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          _endDate == null
                              ? 'Tanggal Akhir'
                              : formatter.format(_endDate!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: _eksporData,
                    icon: const Icon(Icons.download),
                    label: const Text('Mulai Ekspor'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 24,
                      ),
                      textStyle: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
