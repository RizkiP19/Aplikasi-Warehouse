import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
// import 'package:shared_preferences/shared_preferences.dart'; // <-- Tidak perlu lagi di main.dart
// import 'dart:convert'; // <-- Tidak perlu lagi di main.dart

// Import provider dan model Anda
import './picklist_provider.dart'; // Sesuaikan path
import './auth_provider.dart'; // Sesuaikan path
// import './models/user_model.dart'; // <-- Tidak perlu lagi di main.dart

// Import semua halaman Anda
import './pages/login_page.dart';
import './pages/admin/b2b/admin_b2b_page.dart';
import './pages/admin/mp/admin_mp_page.dart';
import './pages/picker/b2b/picker_b2b_dashboard_page.dart';
import './pages/picker/mp/picker_mp_dashboard_page.dart';
import './pages/checker/b2b/checker_b2b_dashboard_page.dart';
import './pages/checker/mp/checker_mp_dashboard_page.dart';
import './pages/packer/packer_b2b_dashboard_page.dart';

void main() async {
  // Hanya perlu memastikan binding diinisialisasi
  WidgetsFlutterBinding.ensureInitialized();

  // Hapus semua logika pre-loading SharedPreferences dari sini

  runApp(
    MultiProvider(
      providers: [
        // Buat AuthProvider di sini, dia akan otomatis load data di constructornya
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        // Jika PicklistProvider butuh AuthProvider, gunakan ProxyProvider
        // Contoh:
        /*
        ChangeNotifierProxyProvider<AuthProvider, PicklistProvider>(
          create: (_) => PicklistProvider(),
          update: (_, auth, previousPicklist) => previousPicklist!..updateAuth(auth),
        ),
        */
        // Jika tidak, buat seperti biasa:
        ChangeNotifierProvider(create: (_) => PicklistProvider()),
      ],
      child: const MyApp(), // Jalankan MyApp seperti biasa
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AwareHouse',
      theme: ThemeData(primarySwatch: Colors.indigo, useMaterial3: true),
      debugShowCheckedModeBanner: false,
      // Gunakan AuthWrapper sebagai home untuk menangani loading dan navigasi awal
      home: const AuthWrapper(),
    );
  }
}

// --- WIDGET BARU UNTUK HANDLE LOADING & NAVIGASI AWAL ---
// --- (Sama seperti yang saya berikan sebelumnya) ---
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        // Saat provider sedang memuat data dari SharedPreferences
        if (authProvider.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Jika sudah selesai loading dan user sudah login
        if (authProvider.isLoggedIn) {
          // Arahkan ke dashboard yang sesuai (Logika ini SAMA seperti di _login())
          final String role = authProvider.user!.role
              .toLowerCase(); // <-- Lowercase untuk konsistensi
          final String division = authProvider.user!.division
              .toUpperCase(); // <-- Uppercase untuk konsistensi

          switch (role) {
            case 'admin':
              return (division == 'B2B')
                  ? const AdminB2BPage()
                  : const AdminMPPage();
            case 'picker':
              return (division == 'B2B')
                  ? const PickerB2BDashboardPage()
                  : const PickerMPDashboardPage();
            case 'checker':
              return (division == 'B2B')
                  ? const CheckerB2BDashboardPage()
                  : const CheckerMPDashboardPage();
            case 'packer':
              // Hanya ada Packer B2B
              return (division == 'B2B')
                  ? const PackerB2BDashboardPage()
                  : const LoginPage(); // Fallback ke login jika divisi salah
            default:
              // Role tidak dikenal, paksa logout
              WidgetsBinding.instance.addPostFrameCallback((_) {
                context.read<AuthProvider>().logout();
              });
              return const LoginPage();
          }
        }
        // Jika sudah selesai loading dan user belum login
        else {
          return const LoginPage();
        }
      },
    );
  }
}

// --- (Opsional) Tambahkan updateAuth di PicklistProvider jika perlu ---
/*
class PicklistProvider with ChangeNotifier {
  AuthProvider? _auth;

  void updateAuth(AuthProvider auth){
     _auth = auth;
     // Lakukan sesuatu saat auth berubah, misal fetch data awal
     // if (auth.isLoggedIn && tasks.isEmpty) {
     //    fetchPicklists(auth.user!.division);
     // }
  }
  // ... sisa kode PicklistProvider
}
*/
