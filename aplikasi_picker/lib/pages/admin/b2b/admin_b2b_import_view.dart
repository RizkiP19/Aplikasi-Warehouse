import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../../api_service.dart'; // Sesuaikan path jika perlu

class AdminB2bImportView extends StatefulWidget {
  const AdminB2bImportView({super.key});
  @override
  State<AdminB2bImportView> createState() => _AdminB2bImportViewState();
}

class _AdminB2bImportViewState extends State<AdminB2bImportView> {
  bool _isLoading = false;
  // String? _currentTask; // Tidak perlu lagi karena hanya ada satu jenis impor
  String _message = 'Silakan impor file pesanan B2B atau unduh template.';
  final ApiService _apiService = ApiService();

  // Fungsi untuk memilih file dan mengunggah (hanya pesanan)
  Future<void> _importPesananFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'xls', 'csv'],
    );

    if (result != null) {
      setState(() {
        _isLoading = true;
        // _currentTask = 'Pesanan'; // Tidak perlu lagi
        _message = 'Mengunggah file Pesanan...';
      });

      final file = result.files.single;
      Map<String, dynamic> response;

      try {
        // Langsung panggil API impor pesanan B2B
        response = await _apiService.importPesananB2B(file);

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
            // _currentTask = null; // Tidak perlu lagi
          });
        }
      }
    } else {
      _showMessage('Pemilihan file dibatalkan.', isError: false);
    }
  }

  // Fungsi untuk mengunduh template (hanya pesanan)
  Future<void> _downloadPesananTemplate() async {
    const String fileName = 'template_pesanan_b2b.xlsx'; // Langsung nama file

    final bool success = await _apiService.downloadTemplate(fileName);

    if (!success && mounted) {
      _showMessage(
        'Gagal membuka link unduhan. Pastikan URL server benar.',
        isError: true,
      );
    }
  }

  void _showMessage(String msg, {bool isError = false}) {
    // (Fungsi ini tidak berubah)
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
      appBar: AppBar(title: const Text('Import Data B2B')),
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
                'Unggah & Unduh Data B2B',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),

              // Tombol Impor Pesanan (satu-satunya tombol impor)
              ElevatedButton.icon(
                icon: const Icon(Icons.receipt_long),
                label: const Text('Impor File Pesanan'),
                onPressed: _isLoading
                    ? null
                    : _importPesananFile, // Panggil fungsi baru
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 16),

              // Hapus Tombol Impor Bundle
              // ElevatedButton.icon( ... ),
              // const SizedBox(height: 24),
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

              // Tombol Download Template Pesanan (satu-satunya tombol download)
              OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Template Pesanan B2B'),
                onPressed: _isLoading
                    ? null
                    : _downloadPesananTemplate, // Panggil fungsi baru
              ),

              // Hapus Row yang berisi dua tombol download
              // Row( ... ),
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
