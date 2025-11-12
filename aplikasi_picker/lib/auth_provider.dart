import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import './api_service.dart'; // Sesuaikan path ini
import './models/user_model.dart'; // Sesuaikan path ini

class AuthProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  User? _user;
  String? _errorMessage;
  bool _isLoading = true; // Default true saat aplikasi dibuka

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;

  // Kunci konsisten untuk SharedPreferences
  static const String _userDataKey = 'userData';

  // Constructor: Otomatis memuat sesi saat provider dibuat
  AuthProvider() {
    _loadUserFromPreferences();
  }

  /// Memuat data pengguna dari SharedPreferences saat aplikasi dimulai.
  Future<void> _loadUserFromPreferences() async {
    // _isLoading sudah true, beri tahu UI
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final userDataString = prefs.getString(_userDataKey);

    if (userDataString != null) {
      try {
        final Map<String, dynamic> userMap = json.decode(userDataString);
        // Buat objek User dari map
        _user = User(
          accountId: userMap['account_id'] ?? '',
          name: userMap['name'] ?? '',
          email: userMap['email'] ?? '',
          role: userMap['role'] ?? '',
          division: userMap['division'] ?? '',
        );
      } catch (e) {
        // Jika data JSON rusak, hapus data lama
        _user = null;
        await _clearUserPreferences();
        if (kDebugMode) {
          print("Error decoding user data: $e. Clearing stored data.");
        }
      }
    } else {
      _user = null; // Tidak ada data tersimpan
    }

    _isLoading = false; // Selesai loading
    notifyListeners(); // Beri tahu UI (loading selesai, state user diperbarui)
  }

  /// Fungsi Login: Memverifikasi via API dan menyimpan sesi jika berhasil.
  Future<bool> login(String accountId) async {
    _isLoading = true; // Mulai loading
    _errorMessage = null;
    notifyListeners();

    try {
      final responseData = await _apiService.login(accountId);

      // Sesuaikan key 'data' jika berbeda di API Anda
      if (responseData['status'] == 'success' && responseData['data'] != null) {
        final userData = responseData['data'];
        _user = User(
          accountId: accountId, // Gunakan ID yang diinput
          name: userData['name'],
          email: userData['email'],
          role: userData['role'],
          division: userData['division'],
        );

        // Simpan data user ke SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        final Map<String, dynamic> userMapToSave = {
          'account_id': accountId,
          'name': userData['name'],
          'email': userData['email'],
          'role': userData['role'],
          'division': userData['division'],
        };
        await prefs.setString(_userDataKey, json.encode(userMapToSave));

        _isLoading = false; // Selesai loading
        notifyListeners();
        return true; // Login berhasil
      } else {
        // Login gagal dari sisi API
        _errorMessage = responseData['message'] ?? 'Login Gagal';
        _user = null; // Pastikan user null
        _isLoading = false; // Selesai loading
        notifyListeners();
        return false; // Login gagal
      }
    } catch (e) {
      // Error koneksi atau lainnya
      _errorMessage = "Koneksi ke server gagal: ${e.toString()}";
      _user = null;
      _isLoading = false; // Selesai loading
      notifyListeners();
      return false; // Login gagal
    } finally {
      // Pastikan loading selalu berhenti
      if (_isLoading) {
        // <-- Hapus '&& mounted'
        _isLoading = false;
        // Tetap panggil notifyListeners(), tidak masalah jika tidak ada listener
        notifyListeners();
      }
    }
  }

  /// Fungsi Logout: Menghapus state user dan data dari SharedPreferences.
  Future<void> logout() async {
    _user = null; // Hapus user dari state
    await _clearUserPreferences(); // Hapus data dari penyimpanan
    notifyListeners(); // Beri tahu UI
  }

  /// Helper untuk menghapus data user dari SharedPreferences.
  Future<void> _clearUserPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userDataKey);
  }
}

// Catatan: Pastikan model User Anda (misal di './models/user_model.dart')
// sudah ada dan sesuai dengan data yang Anda simpan/muat. Contoh:
/*
class User {
  final String accountId;
  final String name;
  final String email;
  final String role;
  final String division;

  User({
    required this.accountId,
    required this.name,
    required this.email,
    required this.role,
    required this.division,
  });

  // Mungkin Anda punya factory fromJson, tapi tidak wajib untuk kode di atas
  // factory User.fromJson(Map<String, dynamic> json) { ... }
}
*/
