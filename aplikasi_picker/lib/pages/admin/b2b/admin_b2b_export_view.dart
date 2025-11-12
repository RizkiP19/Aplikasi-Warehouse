import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../api_service.dart'; // Import ApiService
import '../../../picklist_provider.dart';

class AdminB2BExportView extends StatefulWidget {
  const AdminB2BExportView({super.key});

  @override
  State<AdminB2BExportView> createState() => _AdminB2BExportViewState();
}

class _AdminB2BExportViewState extends State<AdminB2BExportView> {
  DateTime? _startDate;
  DateTime? _endDate;
  final _receiptNumberController = TextEditingController();
  bool _isScannerVisible = false;
  final _scannerController = MobileScannerController();

  // Buat instance dari ApiService
  final ApiService _apiService = ApiService();

  @override
  void dispose() {
    _receiptNumberController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  void _applyFilters() {
    if ((_startDate != null && _endDate == null) ||
        (_startDate == null && _endDate != null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap isi rentang tanggal Awal dan Akhir.'),
        ),
      );
      return;
    }
    Provider.of<PicklistProvider>(context, listen: false).filterTasks(
      startDate: _startDate,
      endDate: _endDate,
      receiptNumber: _receiptNumberController.text,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Filter diterapkan!'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _resetFilters() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _receiptNumberController.clear();
      _isScannerVisible = false;
    });
    Provider.of<PicklistProvider>(context, listen: false).fetchAllTasks();
  }

  // --- FUNGSI EKSPOR YANG SUDAH SEDERHANA ---
  Future<void> _exportData() async {
    try {
      // Panggil fungsi yang sudah ada di ApiService
      await _apiService.launchB2BExportUrl(
        startDate: _startDate,
        endDate: _endDate,
        receiptNumber: _receiptNumberController.text,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll("Exception: ", ""))),
        );
      }
    }
  }

  Widget _buildScannerView() {
    return Container(
      height: 250,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.0),
        child: MobileScanner(
          controller: _scannerController,
          onDetect: (capture) {
            final String? code = capture.barcodes.first.rawValue;
            if (code != null) {
              setState(() {
                _receiptNumberController.text = code;
                _isScannerVisible = false;
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PicklistProvider>();
    final DateFormat formatter = DateFormat('dd-MM-yyyy');

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text(
                    'Filter Laporan',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),

                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16.0),
                      child: TextField(
                        controller: _receiptNumberController,
                        decoration: InputDecoration(
                          labelText: 'Cari atau Scan No. Pesanan',
                          border: InputBorder.none,
                          suffixIcon: IconButton(
                            tooltip: 'Buka/Tutup Scanner',
                            icon: Icon(
                              _isScannerVisible
                                  ? Icons.close
                                  : Icons.qr_code_scanner,
                            ),
                            onPressed: () {
                              setState(() {
                                _isScannerVisible = !_isScannerVisible;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_isScannerVisible) _buildScannerView(),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(
                            _startDate == null
                                ? 'Tgl Awal'
                                : formatter.format(_startDate!),
                          ),
                          onPressed: () => _selectDate(context, true),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(
                            _endDate == null
                                ? 'Tgl Akhir'
                                : formatter.format(_endDate!),
                          ),
                          onPressed: () => _selectDate(context, false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: _applyFilters,
                        child: const Text('Terapkan Filter'),
                      ),
                      TextButton(
                        onPressed: _resetFilters,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 32),
          Text(
            'Preview Data (${provider.tasks.length} Tugas)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : provider.tasks.isEmpty
                ? const Center(
                    child: Text("Tidak ada data untuk filter yang dipilih."),
                  )
                : ListView.builder(
                    itemCount: provider.tasks.length,
                    itemBuilder: (context, index) {
                      final task = provider.tasks[index];
                      return Card(
                        child: ListTile(
                          title: Text(task.pickId),
                          subtitle: Text(task.receiptNumber),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.download_for_offline),
            label: const Text('Ekspor Data yang Difilter ke XLSX'),
            onPressed: _exportData,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
