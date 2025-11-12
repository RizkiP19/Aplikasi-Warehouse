import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../api_service.dart';
import '../../../models/performance_model.dart';

class AdminPerformanceViewB2B extends StatefulWidget {
  const AdminPerformanceViewB2B({super.key});

  @override
  State<AdminPerformanceViewB2B> createState() =>
      _AdminPerformanceViewB2BState();
}

class _AdminPerformanceViewB2BState extends State<AdminPerformanceViewB2B> {
  DateTime? _startDate;
  DateTime? _endDate;
  List<PickerPerformance> _pickerData = [];
  List<CheckerPerformance> _checkerData = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final apiService = ApiService();
    try {
      final data = await apiService.fetchPerformanceData(
        division: 'b2b',
        startDate: _startDate,
        endDate: _endDate,
      );

      final List<PickerPerformance> pickers =
          (data['picker_performance'] as List)
              .map((p) => PickerPerformance.fromJson(p))
              .toList();

      final List<CheckerPerformance> checkers =
          (data['checker_performance'] as List)
              .map((c) => CheckerPerformance.fromJson(c))
              .toList();

      if (mounted) {
        setState(() {
          _pickerData = pickers;
          _checkerData = checkers;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '0j 0m 0d';
    final duration = Duration(seconds: totalSeconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    return '${hours}j ${minutes}m ${seconds}d';
  }

  @override
  Widget build(BuildContext context) {
    final DateFormat formatter = DateFormat('dd-MM-yyyy');

    return SingleChildScrollView(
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
                    'Filter Performa',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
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
                  ElevatedButton(
                    onPressed: _fetchData,
                    child: const Text('Terapkan Filter'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          Text(
            'Performa Picker',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          _buildPickerSection(),

          const SizedBox(height: 24),

          Text(
            'Performa Checker',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          _buildCheckerSection(),
        ],
      ),
    );
  }

  // --- WIDGET BARU UNTUK MENGGABUNGKAN TABEL DAN TOTAL ---
  Widget _buildPickerSection() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_pickerData.isEmpty)
      return const Center(child: Text("Tidak ada data performa Picker."));

    // Kalkulasi Total
    final int totalPickers = _pickerData.length;
    final int totalQty = _pickerData.fold(
      0,
      (sum, item) => sum + item.totalQty,
    );
    final int totalSeconds = _pickerData.fold(
      0,
      (sum, item) => sum + item.totalSeconds,
    );
    final double overallAvg = totalQty > 0 ? totalSeconds / totalQty : 0;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Nama Picker')),
              DataColumn(label: Text('Total Qty')),
              DataColumn(label: Text('Total Waktu')),
              DataColumn(label: Text('Rata-rata (dtk/qty)')),
            ],
            rows: _pickerData.map((data) {
              final double secondsPerQty = data.totalQty > 0
                  ? data.totalSeconds / data.totalQty
                  : 0;
              return DataRow(
                cells: [
                  DataCell(Text(data.name)),
                  DataCell(Text(data.totalQty.toString())),
                  DataCell(Text(_formatDuration(data.totalSeconds))),
                  DataCell(Text(secondsPerQty.toStringAsFixed(1))),
                ],
              );
            }).toList(),
          ),
        ),
        const Divider(height: 24),
        _buildTotalCard(
          totalUsers: totalPickers,
          totalQty: totalQty,
          totalSeconds: totalSeconds,
          overallAvg: overallAvg,
          userRole: "Picker",
        ),
      ],
    );
  }

  Widget _buildCheckerSection() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_checkerData.isEmpty)
      return const Center(child: Text("Tidak ada data performa Checker."));

    // Kalkulasi Total
    final int totalCheckers = _checkerData.length;
    final int totalQty = _checkerData.fold(
      0,
      (sum, item) => sum + item.totalQty,
    );
    final int totalSeconds = _checkerData.fold(
      0,
      (sum, item) => sum + item.totalSeconds,
    );
    final double overallAvg = totalQty > 0 ? totalSeconds / totalQty : 0;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Nama Checker')),
              DataColumn(label: Text('Total Qty Cek')),
              DataColumn(label: Text('Total Waktu')),
              DataColumn(label: Text('Rata-rata (dtk/qty)')),
            ],
            rows: _checkerData.map((data) {
              final double secondsPerQty = data.totalQty > 0
                  ? data.totalSeconds / data.totalQty
                  : 0;
              return DataRow(
                cells: [
                  DataCell(Text(data.name)),
                  DataCell(Text(data.totalQty.toString())),
                  DataCell(Text(_formatDuration(data.totalSeconds))),
                  DataCell(Text(secondsPerQty.toStringAsFixed(1))),
                ],
              );
            }).toList(),
          ),
        ),
        const Divider(height: 24),
        _buildTotalCard(
          totalUsers: totalCheckers,
          totalQty: totalQty,
          totalSeconds: totalSeconds,
          overallAvg: overallAvg,
          userRole: "Checker",
        ),
      ],
    );
  }

  // --- WIDGET BARU UNTUK KARTU TOTAL ---
  Widget _buildTotalCard({
    required int totalUsers,
    required int totalQty,
    required int totalSeconds,
    required double overallAvg,
    required String userRole,
  }) {
    return Card(
      color: Colors.grey[100],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Total Keseluruhan ($userRole)",
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Staff:'),
                Text(
                  '$totalUsers Orang',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Qty Diselesaikan:'),
                Text(
                  '$totalQty Pcs',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Waktu Kerja:'),
                Text(
                  _formatDuration(totalSeconds),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Rata-rata Keseluruhan:'),
                Text(
                  '${overallAvg.toStringAsFixed(1)} dtk/qty',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
