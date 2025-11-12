import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';
import '../../../picklist_provider.dart';
import '../../../auth_provider.dart';
import './admin_mp_detail_page.dart';

class AdminMPHomeView extends StatefulWidget {
  const AdminMPHomeView({super.key});

  @override
  State<AdminMPHomeView> createState() => _AdminMPHomeViewState();
}

class _AdminMPHomeViewState extends State<AdminMPHomeView> {
  DateTime? _selectedDate;
  final _searchController = TextEditingController();
  bool _isScannerVisible = false;
  final _scannerController = MobileScannerController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.isLoggedIn) {
        Provider.of<PicklistProvider>(
          context,
          listen: false,
        ).fetchPicklists(authProvider.user!.division);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _navigateToDetail(String receiptNumber) {
    if (receiptNumber.isEmpty) return;
    if (_isScannerVisible) {
      setState(() => _isScannerVisible = false);
    }
    final provider = Provider.of<PicklistProvider>(context, listen: false);
    try {
      provider.getTaskByReceipt(receiptNumber);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              AdminMPDetailPage(initialReceiptNumber: receiptNumber),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: Picklist "$receiptNumber" tidak ditemukan.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _resetFilters() {
    setState(() {
      _selectedDate = null;
      _searchController.clear();
      if (_isScannerVisible) {
        _isScannerVisible = false;
      }
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      Provider.of<PicklistProvider>(
        context,
        listen: false,
      ).fetchPicklists(authProvider.user!.division);
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final provider = Provider.of<PicklistProvider>(context, listen: false);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        provider.filterTasksByDate(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PicklistProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && provider.tasks.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: 'Langsung ke No. Resi',
                      hintText: 'Ketik atau Scan No. Resi...',
                      border: InputBorder.none,
                      suffixIcon: IconButton(
                        tooltip: 'Buka/Tutup Scanner',
                        icon: Icon(
                          _isScannerVisible
                              ? Icons.close
                              : Icons.qr_code_scanner,
                        ),
                        onPressed: () => setState(
                          () => _isScannerVisible = !_isScannerVisible,
                        ),
                      ),
                    ),
                    onSubmitted: _navigateToDetail,
                  ),
                ),
              ),

              if (_isScannerVisible)
                Container(
                  height: 250,
                  margin: const EdgeInsets.symmetric(vertical: 8.0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8.0),
                    child: MobileScanner(
                      controller: _scannerController,
                      onDetect: (capture) {
                        final String? code = capture.barcodes.first.rawValue;
                        if (code != null) {
                          _searchController.text = code;
                          _navigateToDetail(code);
                        }
                      },
                    ),
                  ),
                ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _selectedDate == null
                          ? 'Filter Tanggal'
                          : 'Tanggal: ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}',
                    ),
                    onPressed: () => _selectDate(context),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Reset'),
                    onPressed: _resetFilters,
                  ),
                ],
              ),
              const Divider(height: 1),

              Expanded(
                child: provider.tasks.isEmpty && !provider.isLoading
                    ? const Center(
                        child: Text(
                          "Tidak ada tugas pada filter yang dipilih.",
                        ),
                      )
                    : ListView.builder(
                        itemCount: provider.tasks.length,
                        itemBuilder: (context, index) {
                          final task = provider.tasks[index];
                          bool isPickerDone = task.pickerProgress >= 100;
                          bool isCheckerDone = task.checkerProgress >= 100;
                          bool isTaskCompleted =
                              task.status == 'selesai' ||
                              (isPickerDone && isCheckerDone);

                          return InkWell(
                            onTap: () => _navigateToDetail(task.receiptNumber),
                            child: Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              elevation: 2,
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.pickId,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      task.receiptNumber,
                                      style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      "Picker: ${task.pickerProgress.toStringAsFixed(0)}%",
                                    ),
                                    const SizedBox(height: 4),
                                    LinearProgressIndicator(
                                      value: task.pickerProgress / 100,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      "Checker: ${task.checkerProgress.toStringAsFixed(0)}%",
                                    ),
                                    const SizedBox(height: 4),
                                    LinearProgressIndicator(
                                      value: task.checkerProgress / 100,
                                    ),
                                    if (!isTaskCompleted &&
                                        (task.pickerProgress > 0 ||
                                            task.checkerProgress > 0))
                                      Align(
                                        alignment: Alignment.bottomRight,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8.0,
                                          ),
                                          child: ElevatedButton(
                                            onPressed: () {
                                              final authProvider =
                                                  Provider.of<AuthProvider>(
                                                    context,
                                                    listen: false,
                                                  );
                                              provider.markAsCompleted(
                                                task.receiptNumber,
                                                authProvider.user!.division,
                                              );
                                            },
                                            child: const Text("Selesaikan"),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
