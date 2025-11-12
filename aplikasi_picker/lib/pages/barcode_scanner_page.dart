import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  final TextEditingController _manualInputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isScanCompleted = false;

  // Fungsi untuk memproses dan mengirim hasil
  void _submitResult(String code) {
    if (code.isEmpty) return; // Jangan lakukan apa-apa jika kosong

    // Pastikan fungsi ini hanya berjalan sekali
    if (!_isScanCompleted) {
      setState(() {
        _isScanCompleted = true;
      });
      // Mengembalikan data hasil scan/input ke halaman sebelumnya
      Navigator.pop(context, code);
    }
  }

  @override
  void initState() {
    super.initState();
    // Otomatis fokus ke text field saat halaman dibuka
    // agar scanner eksternal bisa langsung digunakan.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _manualInputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan atau Input Resi')),
      body: Column(
        children: [
          // Bagian 1: Preview Kamera (Setengah layar atas)
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  onDetect: (capture) {
                    final String? code = capture.barcodes.first.rawValue;
                    if (code != null) {
                      _submitResult(code);
                    }
                  },
                ),
                // Bingkai pemindai untuk membantu user
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ],
            ),
          ),

          // Bagian 2: Input Manual (Setengah layar bawah)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                const Text(
                  'Scan dengan kamera atau',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _manualInputController,
                  focusNode: _focusNode,
                  decoration: const InputDecoration(
                    labelText: 'Masukkan No. Resi Manual',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.keyboard),
                  ),
                  // Ini akan menangkap input dari scanner eksternal (yang diakhiri 'Enter')
                  onSubmitted: _submitResult,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      50,
                    ), // Tombol lebar
                  ),
                  onPressed: () {
                    _submitResult(_manualInputController.text);
                  },
                  child: const Text('Gunakan No. Resi Ini'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
