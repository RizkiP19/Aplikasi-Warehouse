import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class ApiService {
  // GANTI URL INI DENGAN IP ATAU DOMAIN HOSTING ANDA
  final String _baseUrl = "http://10.128.5.252/api";

  /// Mengirim data registrasi pengguna baru.
  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String role,
    String division,
  ) async {
    try {
      final url = Uri.parse("$_baseUrl/register.php");
      final response = await http.post(
        url,
        body: {
          'name': name,
          'email': email,
          'role': role,
          'division': division,
        },
      );
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Melakukan login menggunakan ID Akun.
  Future<Map<String, dynamic>> login(String accountId) async {
    try {
      final url = Uri.parse("$_baseUrl/login.php");
      final response = await http.post(url, body: {'account_id': accountId});
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Mengambil daftar tugas picklist berdasarkan divisi.
  Future<dynamic> fetchPicklists(String division) async {
    try {
      final url = Uri.parse("$_baseUrl/get_picklists.php?division=$division");
      final response = await http.get(url);
      return json.decode(response.body);
    } catch (e) {
      debugPrint("Error fetching picklists: $e");
      return [];
    }
  }

  /// Mengambil data detail spesifik untuk satu task B2B (Admin View).
  Future<Map<String, dynamic>> fetchB2BDetail(
    String receiptNumber,
    String division,
  ) async {
    final url = Uri.parse(
      '$_baseUrl/get_b2b_detail.php?receipt_number=$receiptNumber&division=$division',
    );
    try {
      final response = await http.get(
        url,
        headers: {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic>) {
          if (data.containsKey('error')) {
            throw Exception('Error dari API: ${data['error']}');
          }
          return data;
        } else {
          throw Exception('Format data tidak terduga dari server.');
        }
      } else {
        throw Exception(
          'Gagal memuat detail task. Status Code: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('Error di fetchB2BDetail: $e');
      rethrow;
    }
  }

  /// Mengambil data detail spesifik untuk Checker B2B.
  Future<Map<String, dynamic>> fetchCheckerB2BDetail(
    String receiptNumber,
    String division,
  ) async {
    final url = Uri.parse(
      '$_baseUrl/get_checker_b2b_detail.php?receipt_number=$receiptNumber&division=$division',
    );
    try {
      final response = await http.get(
        url,
        headers: {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic>) {
          if (data.containsKey('error')) {
            throw Exception('Error dari API: ${data['error']}');
          }
          return data;
        } else {
          throw Exception('Format data tidak terduga dari server.');
        }
      } else {
        throw Exception(
          'Gagal memuat detail checker. Status Code: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('Error di fetchCheckerB2BDetail: $e');
      rethrow;
    }
  }

  /// Mengambil detail komponen dari sebuah bundle berdasarkan parent_sku.
  Future<List<dynamic>> fetchBundleComponents(String parentSku) async {
    final uri = Uri.parse(
      "$_baseUrl/get_bundle_components.php?parent_sku=$parentSku",
    );
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Gagal memuat komponen bundle untuk $parentSku');
      }
    } catch (e) {
      debugPrint("Error fetchBundleComponents: $e");
      return [];
    }
  }

  /// Fungsi untuk impor PESANAN B2B.
  Future<Map<String, dynamic>> importPesananB2B(PlatformFile file) async {
    try {
      var uri = Uri.parse("$_baseUrl/impor_pesanan_b2b.php");
      var request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name),
      );
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Fungsi untuk impor PESANAN MP.
  Future<Map<String, dynamic>> importPesananMP(PlatformFile file) async {
    try {
      var uri = Uri.parse("$_baseUrl/impor_pesanan_mp.php");
      var request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name),
      );
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Fungsi untuk impor DEFINISI BUNDLE B2B.
  Future<Map<String, dynamic>> importBundleB2B(
    PlatformFile file,
    String division,
  ) async {
    try {
      var uri = Uri.parse("$_baseUrl/impor_bundle_b2b.php");
      var request = http.MultipartRequest('POST', uri);
      request.fields['division'] = division;
      request.files.add(
        http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name),
      );
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Fungsi untuk impor DEFINISI BUNDLE MP.
  Future<Map<String, dynamic>> importBundleMP(
    PlatformFile file,
    String division,
  ) async {
    try {
      var uri = Uri.parse("$_baseUrl/impor_bundle_mp.php");
      var request = http.MultipartRequest('POST', uri);
      request.fields['division'] = division;
      request.files.add(
        http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name),
      );
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': 'Koneksi Gagal: $e'};
    }
  }

  /// Membuka URL untuk mengunduh file template.
  Future<bool> downloadTemplate(String fileName) async {
    try {
      final url = Uri.parse("$_baseUrl/templates/$fileName");
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
        return true;
      } else {
        debugPrint("Tidak bisa membuka URL: $url");
        return false;
      }
    } catch (e) {
      debugPrint("Error download template: $e");
      return false;
    }
  }

  /// Menandai sebuah tugas picklist sebagai 'selesai'.
  Future<void> markAsCompleted(String receiptNumber, String division) async {
    try {
      final url = Uri.parse("$_baseUrl/complete_task.php");
      await http.post(
        url,
        body: {'receipt_number': receiptNumber, 'division': division},
      );
    } catch (e) {
      debugPrint("Error marking as completed: $e");
    }
  }

  // =======================================================
  // == FUNGSI UPDATE UNTUK ALUR KERJA SPESIFIK ==
  // =======================================================

  /// Khusus untuk Picker (MP & B2B). Memanggil skrip `update_picker_scan.php`.
  Future<void> updatePickerScan(
    String receiptNumber,
    String sku,
    String userId,
    String division,
  ) async {
    try {
      final url = Uri.parse("$_baseUrl/update_picker_scan.php");
      await http.post(
        url,
        body: {
          'receipt_number': receiptNumber,
          'sku': sku,
          'user_id': userId,
          'division': division,
        },
      );
    } catch (e) {
      debugPrint("Error updatePickerScan: $e");
    }
  }

  // --- MODIFIKASI DIMULAI DI SINI ---
  /// Khusus untuk Checker (MP & B2B). Memanggil skrip yang sesuai.
  Future<void> saveCheckerScan(
    String receiptNumber,
    String sku,
    String noPacking, // Akan kosong untuk MP
    String userId,
    String division, // Dibutuhkan untuk memilih endpoint
  ) async {
    // Pilih URL endpoint berdasarkan divisi
    final String endpoint = (division.toLowerCase() == 'b2b')
        ? "update_checker_b2b_scan.php" // Endpoint B2B baru
        : "update_checker_scan.php"; // Endpoint lama (implisitnya untuk MP)

    final url = Uri.parse(
      "$_baseUrl/$endpoint",
    ); // Gunakan endpoint yang dipilih

    try {
      await http.post(
        url,
        body: {
          'receipt_number': receiptNumber,
          'sku': sku,
          'no_packing': noPacking, // Tetap kirim
          'user_id': userId,
          'division': division, // Tetap kirim jika endpoint lama masih butuh
        },
      );
      // Anda bisa tambahkan pengecekan response di sini jika API mengembalikan status
    } catch (e) {
      debugPrint("Error saveCheckerScan ($division): $e");
      // Pertimbangkan melempar error agar UI tahu jika gagal
      // throw Exception("Gagal menyimpan data scan checker: $e");
    }
  }
  // --- AKHIR MODIFIKASI ---

  /// Khusus untuk Packer B2B. Memanggil skrip `update_packer_scan.php`.
  Future<void> savePackerAssociation(
    String receiptNumber,
    String cartonNumber,
    String packingNumber,
    String userId,
    // Tambahkan division jika API Anda memerlukannya
    // String division,
  ) async {
    try {
      final url = Uri.parse("$_baseUrl/update_packer_scan.php");
      await http.post(
        url,
        body: {
          'receipt_number': receiptNumber,
          'no_ctn': cartonNumber,
          'no_packing': packingNumber,
          'user_id': userId,
          // 'division': division, // Uncomment jika perlu
        },
      );
    } catch (e) {
      debugPrint("Error savePackerAssociation: $e");
    }
  }

  /// Membuka URL ekspor B2B dengan parameter filter.
  Future<void> launchB2BExportUrl({
    DateTime? startDate,
    DateTime? endDate,
    String? receiptNumber,
  }) async {
    String startDateString = startDate != null
        ? DateFormat('yyyy-MM-dd').format(startDate)
        : '';
    String endDateString = endDate != null
        ? DateFormat('yyyy-MM-dd').format(endDate)
        : '';
    String receiptNum = receiptNumber ?? '';

    final Uri url = Uri.parse(
      '$_baseUrl/ekspor_b2b.php?startDate=$startDateString&endDate=$endDateString&receiptNumber=$receiptNum',
    );

    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw Exception('Tidak bisa memulai proses download.');
    }
  }

  /// Mengambil data performa dari server.
  Future<Map<String, dynamic>> fetchPerformanceData({
    required String division,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    String startDateString = startDate != null
        ? DateFormat('yyyy-MM-dd').format(startDate)
        : '';
    String endDateString = endDate != null
        ? DateFormat('yyyy-MM-dd').format(endDate)
        : '';

    final url = Uri.parse(
      "$_baseUrl/get_performance.php?division=$division&startDate=$startDateString&endDate=$endDateString",
    );
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Gagal memuat data performa');
      }
    } catch (e) {
      throw Exception('Tidak dapat terhubung ke server.');
    }
  }

  // ===================================================================
  // --- ▼▼▼ FUNGSI BARU DITAMBAHKAN DI SINI ▼▼▼ ---
  // ===================================================================

  /// Menyimpan data yang di-edit dari halaman Admin B2B (Data PO & Packing)
  Future<void> updateAdminTaskDetails(Map<String, dynamic> body) async {
    final url = Uri.parse("$_baseUrl/update_admin_b2b_task.php");

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json',
        },
        body: json.encode(body),
      );

      // --- PERBAIKAN DIMULAI DI SINI ---
      if (response.statusCode < 200 || response.statusCode >= 300) {
        // Jika status code adalah error (seperti 500)
        String errorMessage = 'Gagal update. Status: ${response.statusCode}';

        try {
          // Kita coba decode body-nya, siapa tahu ada JSON error dari PHP
          final data = json.decode(response.body);
          if (data is Map<String, dynamic> && data.containsKey('message')) {
            // INI DIA! Ambil pesan error dari PHP
            errorMessage = data['message'];
          } else {
            // Jika JSON-nya aneh, tampilkan body mentah
            errorMessage = response.body;
          }
        } catch (e) {
          // Jika body-nya bukan JSON (mungkin HTML), tampilkan apa adanya
          errorMessage =
              'Gagal update. Status: ${response.statusCode} | Respon: ${response.body}';
        }

        // Lempar pesan error yang lebih jelas
        throw Exception(errorMessage);
      }
      // --- AKHIR PERBAIKAN ---

      // Jika sukses (status 2xx)
      debugPrint("API updateAdminTaskDetails sukses: ${response.body}");
      final data = json.decode(response.body);
      if (data is Map<String, dynamic> && data.containsKey('error')) {
        throw Exception('Error dari API: ${data['error']}');
      }
    } catch (e) {
      // Tangkap error koneksi atau error yang kita lempar di atas
      debugPrint("Error di ApiService.updateAdminTaskDetails: $e");
      // Lempar ulang agar Provider bisa menangkap
      rethrow;
    }
  }

  // ===================================================================
  // --- ▲▲▲ AKHIR DARI FUNGSI BARU ▲▲▲ ---
  // ===================================================================
} // <-- Ini adalah akhir dari class ApiService
