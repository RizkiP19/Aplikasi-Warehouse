import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../../api_service.dart'; // Sesuaikan path jika perlu

class AdminMpImportView extends StatefulWidget {
  const AdminMpImportView({super.key});
  @override
  State<AdminMpImportView> createState() => _AdminMpImportViewState();
}

class _AdminMpImportViewState extends State<AdminMpImportView> {
  bool _isLoading = false;
  String? _currentTask;
  String _message = 'Silakan pilih jenis data untuk diimpor atau diunduh.';
  final ApiService _apiService = ApiService();

  // Fungsi untuk memilih file dan mengunggah berdasarkan tipe
  Future<void> _importFile(String importType) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'xls', 'csv'],
    );

    if (result != null) {
      setState(() {
        _isLoading = true;
        _currentTask = importType;
        _message = 'Mengunggah file $importType...';
      });

      final file = result.files.single;
      Map<String, dynamic> response;

      try {
        if (importType == 'Pesanan') {
          // Panggil API khusus untuk impor pesanan MP
          response = await _apiService.importPesananMP(file);
        } else {
          // 'Bundle'
          // Panggil API untuk impor bundle MP
          response = await _apiService.importBundleMP(file, 'mp');
        }
        _showMessage(
          response['message'] ?? 'Terjadi error tidak dikenal.',
          isError: response['status'] != 'success',
        );
      } catch (e) {
        _showMessage('Terjadi kesalahan: $e', isError: true);
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _currentTask = null;
          });
        }
      }
    } else {
      _showMessage('Pemilihan file dibatalkan.', isError: false);
    }
  }

  // Fungsi untuk mengunduh template
  Future<void> _downloadTemplate(String templateType) async {
    final String fileName = templateType == 'pesanan'
        ? 'template_pesanan_mp.xlsx'
        : 'template_bundle.xlsx';

    // Panggil fungsi yang sudah terpusat di ApiService
    final bool success = await _apiService.downloadTemplate(fileName);

    if (!success && mounted) {
      _showMessage(
        'Gagal membuka link unduhan. Pastikan URL server benar.',
        isError: true,
      );
    }
  }

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    setState(() => _message = msg);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import Data MP')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.upload_file_rounded,
                size: 80,
                color: Colors.indigo,
              ),
              const SizedBox(height: 24),
              const Text(
                'Unggah & Unduh Data MP',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),

              // Tombol terpisah untuk Impor Pesanan
              ElevatedButton.icon(
                icon: const Icon(Icons.receipt_long),
                label: const Text('Impor File Pesanan'),
                // Tombol dinonaktifkan jika task lain sedang berjalan
                onPressed: (_isLoading && _currentTask != 'Pesanan')
                    ? null
                    : () => _importFile('Pesanan'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 16),

              // Tombol terpisah untuk Impor Bundle
              ElevatedButton.icon(
                icon: const Icon(Icons.inventory_2),
                label: const Text('Impor Definisi Bundle'),
                // Tombol dinonaktifkan jika task lain sedang berjalan
                onPressed: (_isLoading && _currentTask != 'Bundle')
                    ? null
                    : () => _importFile('Bundle'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              const Text(
                'Unduh Template:',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              // Dua tombol download terpisah
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('Template Pesanan'),
                      onPressed: _isLoading
                          ? null
                          : () => _downloadTemplate('pesanan'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('Template Bundle'),
                      onPressed: _isLoading
                          ? null
                          : () => _downloadTemplate('bundle'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              if (_isLoading)
                Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(_message, textAlign: TextAlign.center),
                  ],
                )
              else
                Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
