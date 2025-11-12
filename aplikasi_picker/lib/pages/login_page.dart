import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../auth_provider.dart';
import './register_page.dart';
// Impor semua kemungkinan halaman tujuan
import './admin/b2b/admin_b2b_page.dart';
import './admin/mp/admin_mp_page.dart';
import './picker/b2b/picker_b2b_dashboard_page.dart';
import './picker/mp/picker_mp_dashboard_page.dart';
import './checker/b2b/checker_b2b_dashboard_page.dart';
import './checker/mp/checker_mp_dashboard_page.dart';
import './packer/packer_b2b_dashboard_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _accountIdController = TextEditingController();
  final _focusNode = FocusNode();
  bool _isLoading = false;
  // bool _isScannerVisible = false; // <-- Dihapus
  final MobileScannerController _scannerController = MobileScannerController();

  @override
  void dispose() {
    _accountIdController.dispose();
    _focusNode.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_accountIdController.text.isEmpty) {
      _showError("Harap isi Account ID.");
      return;
    }
    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final bool isLoggedIn = await authProvider.login(_accountIdController.text);

    if (!mounted) return;

    if (isLoggedIn) {
      final String role = authProvider.user!.role;
      final String division = authProvider.user!.division;
      Widget destinationPage;

      // Logika Navigasi (Tidak berubah)
      if (role == 'Admin') {
        destinationPage = (division == 'B2B')
            ? const AdminB2BPage()
            : const AdminMPPage();
      } else if (role == 'Picker') {
        destinationPage = (division == 'B2B')
            ? const PickerB2BDashboardPage()
            : const PickerMPDashboardPage();
      } else if (role == 'Checker') {
        destinationPage = (division == 'B2B')
            ? const CheckerB2BDashboardPage()
            : const CheckerMPDashboardPage();
      } else if (role == 'Packer') {
        if (division == 'B2B') {
          destinationPage = const PackerB2BDashboardPage();
        } else {
          _showError("Kombinasi Peran dan Divisi tidak valid.");
          setState(() => _isLoading = false);
          return;
        }
      } else {
        _showError("Role pengguna tidak dikenali: '$role'");
        setState(() => _isLoading = false);
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => destinationPage),
      );
    } else {
      _showError(authProvider.errorMessage ?? "Terjadi error tidak dikenal.");
    }

    // Set isLoading menjadi false hanya jika tidak ada navigasi atau error
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    // (Fungsi ini tidak berubah)
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  // --- FUNGSI BARU: Menampilkan scanner dalam dialog (pop-up) ---
  Future<void> _showScannerDialog() async {
    await _scannerController.start();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Scan ID User"),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null) {
                _scannerController.stop(); // Hentikan kamera
                Navigator.of(context).pop(); // Tutup dialog
                _accountIdController.text = code; // Set ID
                _login(); // Langsung proses login
              }
            },
          ),
        ),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () {
              _scannerController.stop(); // Hentikan kamera
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );

    // Setelah dialog ditutup, kembalikan fokus
    _focusNode.requestFocus();
  }
  // --- AKHIR FUNGSI BARU ---

  Widget _buildInputView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.person_pin_circle_outlined,
          size: 80,
          color: Colors.indigo,
        ),
        const SizedBox(height: 16),
        const Text(
          "Verifikasi ID Anda",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          "Masukkan atau Scan ID User Anda",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 24),
        Card(
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _accountIdController,
                    focusNode: _focusNode,
                    decoration: const InputDecoration(
                      labelText: 'ID User',
                      border: InputBorder.none,
                    ),
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _login(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  // --- PERUBAHAN ---
                  onPressed: _showScannerDialog, // Panggil dialog
                  // --- AKHIR PERUBAHAN ---
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ElevatedButton(
                onPressed: _login,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text("LOGIN"),
              ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const RegisterPage()),
            );
          },
          child: const Text("Belum punya akun? Registrasi di sini"),
        ),
      ],
    );
  }

  // Widget _buildScannerView() { ... } // <-- Seluruh fungsi ini dihapus

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Login AwareHouse")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        // --- PERUBAHAN ---
        // Tidak perlu lagi kondisional, selalu tampilkan _buildInputView
        child: _buildInputView(),
        // --- AKHIR PERUBAHAN ---
      ),
    );
  }
}
