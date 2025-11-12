import 'package:flutter/material.dart';
import '../api_service.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  String? _selectedRole;
  String? _selectedDivision;

  // Daftar peran untuk setiap divisi
  final List<String> _divisions = ['B2B', 'MP'];
  final List<String> _b2bRoles = [
    'Admin',
    'Picker',
    'Checker',
    'Packer',
  ]; // 'Packer' ditambahkan di sini
  final List<String> _mpRoles = ['Admin', 'Picker', 'Checker'];

  // Daftar peran yang akan ditampilkan di dropdown, diisi secara dinamis
  List<String> _currentRoles = [];

  bool _isLoading = false;
  final ApiService _apiService = ApiService();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _selectedRole == null ||
        _selectedDivision == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Harap isi semua kolom.")));
      return;
    }
    setState(() => _isLoading = true);

    final responseData = await _apiService.register(
      _nameController.text,
      _emailController.text,
      _selectedRole!,
      _selectedDivision!,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(responseData['message']),
        backgroundColor: responseData['status'] == 'success'
            ? Colors.green
            : Colors.red,
      ),
    );

    if (responseData['status'] == 'success') {
      Navigator.pop(context);
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Registrasi Akun")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama Lengkap'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),

            // Dropdown Divisi
            DropdownButtonFormField<String>(
              hint: const Text('Pilih Divisi'),
              value: _selectedDivision,
              items: _divisions.map((String division) {
                return DropdownMenuItem<String>(
                  value: division,
                  child: Text(division),
                );
              }).toList(),
              onChanged: (newValue) {
                setState(() {
                  _selectedDivision = newValue;
                  _selectedRole = null; // Reset pilihan peran
                  // Update daftar peran berdasarkan divisi yang dipilih
                  if (newValue == 'B2B') {
                    _currentRoles = _b2bRoles;
                  } else if (newValue == 'MP') {
                    _currentRoles = _mpRoles;
                  } else {
                    _currentRoles = [];
                  }
                });
              },
            ),
            const SizedBox(height: 12),

            // Dropdown Peran (Role) yang dinamis
            DropdownButtonFormField<String>(
              hint: const Text('Pilih Peran'),
              value: _selectedRole,
              // Tampilkan dropdown hanya jika divisi sudah dipilih
              items: _selectedDivision == null
                  ? []
                  : _currentRoles.map((String role) {
                      return DropdownMenuItem<String>(
                        value: role,
                        child: Text(role),
                      );
                    }).toList(),
              onChanged: (newValue) => setState(() => _selectedRole = newValue),
            ),
            const SizedBox(height: 20),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _register,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text("BUAT AKUN"),
                  ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Sudah punya akun? Login di sini"),
            ),
          ],
        ),
      ),
    );
  }
}
