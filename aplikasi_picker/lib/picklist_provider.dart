import 'package:flutter/foundation.dart';
import './api_service.dart';
import '../models/pick_item_model.dart'; // Pastikan path ini benar
import 'dart:convert'; // <-- Tambahkan ini jika belum ada
import 'package:http/http.dart' as http; // <-- Tambahkan ini jika belum ada

// (Asumsi model PickItem dan BundleComponent diimpor dari pick_item_model.dart)
// (Definisi class PicklistTask Anda ada di sini)
class PicklistTask {
  final String receiptNumber;
  final String pickId;
  String status;
  final String? pickerName;
  final String? checkerName;
  final String? packerName;
  final DateTime createdAt;
  final List<PickItem> items;
  Map<String, List<String>> packingAssociations;
  List<String> unassignedPackingNumbers;
  List<String> allPackingNumbers;

  PicklistTask({
    required this.receiptNumber,
    required this.pickId,
    required this.status,
    required this.createdAt,
    required this.items,
    this.pickerName,
    this.checkerName,
    this.packerName,
    this.packingAssociations = const {},
    this.unassignedPackingNumbers = const [],
    this.allPackingNumbers = const [],
  });

  factory PicklistTask.fromRawJson(
    Map<String, dynamic> json,
    List<PickItem> processedItems,
  ) {
    Map<String, List<String>> associations = {};
    if (json['packing_associations'] != null &&
        json['packing_associations'] is Map) {
      (json['packing_associations'] as Map).forEach((key, value) {
        if (value is List) {
          associations[key] = List<String>.from(value);
        }
      });
    }
    List<String> unassigned = json['unassigned_packing_numbers'] != null
        ? List<String>.from(
            json['unassigned_packing_numbers'].where((item) => item != null),
          )
        : [];
    List<String> allPackings = json['all_packing_numbers'] != null
        ? List<String>.from(
            json['all_packing_numbers'].where((item) => item != null),
          )
        : [];

    return PicklistTask(
      receiptNumber: json['receipt_number'] ?? '',
      pickId: json['pick_id'] ?? '',
      status: json['status'] ?? 'baru',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      items: processedItems,
      pickerName: json['picker_name'],
      checkerName: json['checker_name'],
      packerName: json['packer_name'],
      packingAssociations: associations,
      unassignedPackingNumbers: unassigned,
      allPackingNumbers: allPackings,
    );
  }

  double get pickerProgress {
    if (items.isEmpty) return 1.0;
    int totalQtyNeeded = 0;
    int totalQtyScanned = 0;
    for (final item in items) {
      if (item.isBundle) {
        for (final component in item.components) {
          totalQtyNeeded += component.qtyInBundle * item.qty;
          totalQtyScanned += component.qtyScan;
        }
      } else {
        totalQtyNeeded += item.qty;
        totalQtyScanned += item.qtyScan;
      }
    }
    if (totalQtyNeeded == 0) return 1.0;
    return totalQtyScanned / totalQtyNeeded;
  }

  double get checkerProgress {
    if (items.isEmpty) return 1.0;
    int totalQtyNeeded = 0;
    int totalQtyScanned = 0;
    for (final item in items) {
      if (item.isBundle) {
        for (final component in item.components) {
          totalQtyNeeded += component.qtyInBundle * item.qty;
          totalQtyScanned += component.qtyScanChecker;
        }
      } else {
        totalQtyNeeded += item.qty;
        totalQtyScanned += item.qtyScanChecker;
      }
    }
    if (totalQtyNeeded == 0) return 1.0;
    return totalQtyScanned / totalQtyNeeded;
  }

  double get packerProgress {
    if (items.isEmpty) return 1.0;
    int totalPackings = allPackingNumbers.length;
    if (totalPackings == 0) return 0.0;
    int completedCount = 0;
    packingAssociations.forEach((cartonNumber, packingList) {
      completedCount += packingList.length;
    });
    return completedCount / totalPackings;
  }
}
// Akhir definisi PicklistTask

class PicklistProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<PicklistTask> _allTasks = [];
  List<PicklistTask> _filteredTasks = [];
  bool _isLoading = false;

  List<PicklistTask> get tasks => _filteredTasks;
  bool get isLoading => _isLoading;

  Future<void> fetchPicklists(String division) async {
    _isLoading = true;
    notifyListeners();
    try {
      final responseData = await _apiService.fetchPicklists(division);
      if (responseData is List) {
        _allTasks = await _processAndHydrateTasks(responseData);
        _filteredTasks = _allTasks;
      } else {
        _allTasks = [];
        _filteredTasks = [];
      }
    } catch (e) {
      _allTasks = [];
      _filteredTasks = [];
      debugPrint("Error di fetchPicklists: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<PicklistTask>> _processAndHydrateTasks(
    List<dynamic> rawTasks,
  ) async {
    List<PicklistTask> processedTasks = [];
    for (var rawTaskJson in rawTasks) {
      List<PickItem> processedItems = [];
      var rawItemsList = rawTaskJson['items'] as List? ?? [];
      for (var rawItemJson in rawItemsList) {
        PickItem tempItem = PickItem.fromJson(rawItemJson);
        if (tempItem.isBundle) {
          try {
            final rawComponents = await _apiService.fetchBundleComponents(
              tempItem.parent_sku!,
            );
            tempItem.components = rawComponents
                .map((c) => BundleComponent.fromJson(c))
                .toList();
          } catch (e) {
            debugPrint(
              "Gagal mengambil komponen untuk ${tempItem.parent_sku}: $e",
            );
            tempItem.components = [];
          }
        }
        processedItems.add(tempItem);
      }
      processedTasks.add(PicklistTask.fromRawJson(rawTaskJson, processedItems));
    }
    return processedTasks;
  }

  /// Mengambil data detail terbaru untuk Admin B2B dan memperbarui state.
  Future<void> refreshTaskDetail(String receiptNumber, String division) async {
    // Tidak set _isLoading=true di sini agar tidak mengganggu list utama
    try {
      final Map<String, dynamic> rawTaskJson = await _apiService.fetchB2BDetail(
        receiptNumber,
        division,
      );
      List<PickItem> processedItems = [];
      var rawItemsList = rawTaskJson['items'] as List? ?? [];
      for (var rawItemJson in rawItemsList) {
        PickItem tempItem = PickItem.fromJson(rawItemJson);
        if (tempItem.isBundle) {
          try {
            final rawComponents = await _apiService.fetchBundleComponents(
              tempItem.parent_sku!,
            );
            tempItem.components = rawComponents
                .map((c) => BundleComponent.fromJson(c))
                .toList();
          } catch (e) {
            debugPrint(
              "Gagal mengambil komponen untuk ${tempItem.parent_sku}: $e",
            );
            tempItem.components = [];
          }
        }
        processedItems.add(tempItem);
      }
      final refreshedTask = PicklistTask.fromRawJson(
        rawTaskJson,
        processedItems,
      );
      final indexAll = _allTasks.indexWhere(
        (t) => t.receiptNumber == receiptNumber,
      );
      if (indexAll != -1)
        _allTasks[indexAll] = refreshedTask;
      else
        _allTasks.add(refreshedTask);
      final indexFiltered = _filteredTasks.indexWhere(
        (t) => t.receiptNumber == receiptNumber,
      );
      if (indexFiltered != -1)
        _filteredTasks[indexFiltered] = refreshedTask;
      else
        _filteredTasks.add(refreshedTask);
      notifyListeners(); // Update UI setelah data di-refresh
    } catch (e) {
      debugPrint("Error di refreshTaskDetail: $e");
      rethrow;
    }
    // Tidak ada finally isLoading=false
  }

  // --- FUNGSI BARU UNTUK DETAIL CHECKER B2B ---
  /// Mengambil data detail terbaru untuk Checker B2B dan memperbarui state.
  Future<void> refreshCheckerTaskDetail(
    String receiptNumber,
    String division,
  ) async {
    // Tidak set _isLoading=true di sini agar tidak mengganggu list utama
    try {
      // Panggil API detail checker yang baru
      final Map<String, dynamic> rawTaskJson = await _apiService
          .fetchCheckerB2BDetail(
            receiptNumber,
            division,
          ); // Panggil fungsi API baru

      // Proses data mentah (Sama seperti refreshTaskDetail)
      List<PickItem> processedItems = [];
      var rawItemsList = rawTaskJson['items'] as List? ?? [];
      for (var rawItemJson in rawItemsList) {
        PickItem tempItem = PickItem.fromJson(rawItemJson);
        if (tempItem.isBundle) {
          // Logika bundle (jika B2B mungkin punya)
          try {
            final rawComponents = await _apiService.fetchBundleComponents(
              tempItem.parent_sku!,
            );
            tempItem.components = rawComponents
                .map((c) => BundleComponent.fromJson(c))
                .toList();
          } catch (e) {
            debugPrint(
              "Gagal mengambil komponen B2B (Checker): ${tempItem.parent_sku}: $e",
            );
            tempItem.components = [];
          }
        }
        processedItems.add(tempItem);
      }

      // Buat objek PicklistTask yang sudah di-refresh
      final refreshedTask = PicklistTask.fromRawJson(
        rawTaskJson,
        processedItems,
      );

      // Ganti task lama di _allTasks dan _filteredTasks
      final indexAll = _allTasks.indexWhere(
        (t) => t.receiptNumber == receiptNumber,
      );
      if (indexAll != -1)
        _allTasks[indexAll] = refreshedTask;
      else
        _allTasks.add(refreshedTask);

      final indexFiltered = _filteredTasks.indexWhere(
        (t) => t.receiptNumber == receiptNumber,
      );
      if (indexFiltered != -1)
        _filteredTasks[indexFiltered] = refreshedTask;
      else
        _filteredTasks.add(refreshedTask);

      // Panggil notifyListeners setelah data berhasil diupdate
      notifyListeners();
    } catch (e) {
      debugPrint("Error di refreshCheckerTaskDetail: $e");
      // Jangan notifyListeners jika error agar state lama tidak hilang
      rethrow; // Lemparkan error agar UI bisa menangani
    }
    // Tidak ada finally isLoading=false
  }
  // --- AKHIR FUNGSI BARU ---

  /// Mengembalikan task berdasarkan Receipt Number, atau task dummy jika tidak ada.
  PicklistTask getTaskByReceipt(String receiptNumber) {
    return _allTasks.firstWhere(
      (task) => task.receiptNumber == receiptNumber,
      orElse: () => PicklistTask(
        receiptNumber: receiptNumber,
        pickId: 'Memuat...',
        status: 'baru',
        createdAt: DateTime.now(),
        items: [],
      ),
    );
  }

  /// Melempar Exception jika task dengan Pick ID tidak ditemukan.
  PicklistTask getTaskByPickId(String pickId) {
    return _allTasks.firstWhere(
      (task) => task.pickId == pickId,
      orElse: () =>
          throw Exception('Tugas dengan ID Pick $pickId tidak ditemukan'),
    );
  }

  void updateScannedQuantity(
    String receiptNumber,
    String scannedSku,
    String userId,
    String division,
  ) {
    try {
      final task = getTaskByReceipt(receiptNumber);
      if (task.pickId == 'Memuat...')
        throw Exception('Task belum dimuat.'); // Cek task dummy
      bool itemFound = false;
      for (var item in task.items) {
        if (!item.isBundle && item.sku == scannedSku) {
          if (item.qtyScan < item.qty) {
            item.qtyScan++;
            _apiService.updatePickerScan(
              receiptNumber,
              item.sku,
              userId,
              division,
            );
          }
          itemFound = true;
          break;
        } else if (item.isBundle) {
          for (var component in item.components) {
            if (component.componentSku == scannedSku) {
              int totalNeeded = component.qtyInBundle * item.qty;
              if (component.qtyScan < totalNeeded) {
                component.qtyScan++;
                _apiService.updatePickerScan(
                  receiptNumber,
                  component.componentSku,
                  userId,
                  division,
                );
              }
              _checkAndUpdateBundleStatus(item);
              itemFound = true;
              break;
            }
          }
        }
        if (itemFound) break;
      }
      if (itemFound)
        notifyListeners();
      else
        throw Exception('SKU "$scannedSku" tidak ditemukan.');
    } catch (e) {
      debugPrint("Error di updateScannedQuantity: $e");
      rethrow;
    }
  }

  void _checkAndUpdateBundleStatus(PickItem bundleItem) {
    if (!bundleItem.isBundle || bundleItem.components.isEmpty) return;
    int completedSets = 0;
    for (int i = 0; i < bundleItem.qty; i++) {
      bool setComplete = true;
      for (var component in bundleItem.components) {
        int neededForThisSet = (i + 1) * component.qtyInBundle;
        if (component.qtyScan < neededForThisSet) {
          setComplete = false;
          break;
        }
      }
      if (setComplete) completedSets++;
    }
    bundleItem.qtyScan = completedSets;
  }

  void updateCheckedQuantity(
    String receiptNumber,
    String scannedSku,
    String userId,
    String division, {
    String? noPacking,
  }) {
    try {
      final task = getTaskByReceipt(receiptNumber);
      if (task.pickId == 'Memuat...')
        throw Exception('Task belum dimuat.'); // Cek task dummy
      bool itemFound = false;
      for (var item in task.items) {
        if (!item.isBundle && item.sku == scannedSku) {
          if (item.qtyScanChecker < item.qty) {
            item.qtyScanChecker++;
            _apiService.saveCheckerScan(
              receiptNumber,
              item.sku,
              noPacking ?? '',
              userId,
              division,
            );
            // --- TAMBAHAN: Update scannedPackingDetails secara lokal ---
            // Ini asumsi sederhana, mungkin perlu logika lebih kompleks jika qty > 1
            if (!item.scannedPackingDetails.any(
              (d) => d.packingNumber == noPacking && d.packedQty > 0,
            )) {
              item.scannedPackingDetails.add(
                PackingDetailInfo(
                  packingNumber: noPacking ?? '?',
                  packedQty: 1,
                ),
              );
            }
            // --- AKHIR TAMBAHAN ---
          }
          itemFound = true;
          break;
        } else if (item.isBundle) {
          for (var component in item.components) {
            if (component.componentSku == scannedSku) {
              int totalNeeded = component.qtyInBundle * item.qty;
              if (component.qtyScanChecker < totalNeeded) {
                component.qtyScanChecker++;
                _apiService.saveCheckerScan(
                  receiptNumber,
                  component.componentSku,
                  '',
                  userId,
                  division,
                );
                // Tambahan untuk bundle jika perlu update packing details
              }
              _checkAndUpdateBundleStatusChecker(item);
              itemFound = true;
              break;
            }
          }
        }
        if (itemFound) break;
      }
      if (itemFound)
        notifyListeners();
      else
        throw Exception('SKU "$scannedSku" tidak ditemukan.');
    } catch (e) {
      debugPrint("Error di updateCheckedQuantity: $e");
      rethrow;
    }
  }

  void _checkAndUpdateBundleStatusChecker(PickItem bundleItem) {
    if (!bundleItem.isBundle || bundleItem.components.isEmpty) return;
    int completedSets = 0;
    for (int i = 0; i < bundleItem.qty; i++) {
      bool setComplete = true;
      for (var component in bundleItem.components) {
        int neededForThisSet = (i + 1) * component.qtyInBundle;
        if (component.qtyScanChecker < neededForThisSet) {
          setComplete = false;
          break;
        }
      }
      if (setComplete) completedSets++;
    }
    bundleItem.qtyScanChecker = completedSets;
  }

  void associateCartonAndPacking(
    String receiptNumber,
    String cartonNumber,
    String packingNumber,
    String userId,
    String division,
  ) {
    try {
      final task = getTaskByReceipt(receiptNumber);
      if (task.pickId == 'Memuat...')
        throw Exception('Task belum dimuat.'); // Cek task dummy

      if (!task.packingAssociations.containsKey(cartonNumber)) {
        task.packingAssociations[cartonNumber] = [];
      }
      if (!task.packingAssociations[cartonNumber]!.contains(packingNumber)) {
        task.packingAssociations[cartonNumber]!.add(packingNumber);
      }
      task.unassignedPackingNumbers.remove(packingNumber);
      notifyListeners();
      _apiService.savePackerAssociation(
        receiptNumber,
        cartonNumber,
        packingNumber,
        userId,
      );
    } catch (e) {
      debugPrint("Error di associateCartonAndPacking: $e");
      rethrow;
    }
  }

  List<PicklistTask> filterTasks({
    DateTime? startDate,
    DateTime? endDate,
    String? receiptNumber,
  }) {
    List<PicklistTask> results = List.from(_allTasks);
    if (receiptNumber != null && receiptNumber.isNotEmpty) {
      results = results
          .where(
            (task) => task.receiptNumber.toLowerCase().contains(
              receiptNumber.toLowerCase(),
            ),
          )
          .toList();
    }
    if (startDate != null && endDate != null) {
      endDate = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      results = results
          .where(
            (task) =>
                !task.createdAt.isBefore(startDate) &&
                !task.createdAt.isAfter(endDate!),
          )
          .toList();
    }
    _filteredTasks = results;
    notifyListeners();
    return _filteredTasks;
  }

  void filterTasksByDate(DateTime selectedDate) {
    _filteredTasks = _allTasks.where((task) {
      return task.createdAt.year == selectedDate.year &&
          task.createdAt.month == selectedDate.month &&
          task.createdAt.day == selectedDate.day;
    }).toList();
    notifyListeners();
  }

  void fetchAllTasks() {
    _filteredTasks = _allTasks;
    notifyListeners();
  }

  Future<void> markAsCompleted(String receiptNumber, String division) async {
    try {
      final task = getTaskByReceipt(receiptNumber);
      if (task.pickId == 'Memuat...')
        throw Exception('Task belum dimuat.'); // Cek task dummy
      task.status = 'selesai';
      notifyListeners();
      await _apiService.markAsCompleted(receiptNumber, division);
      await fetchPicklists(division);
    } catch (e) {
      debugPrint("Error saat menandai selesai: $e");
    }
  }

  // ===================================================================
  // --- ▼▼▼ FUNGSI BARU DITAMBAHKAN DI SINI ▼▼▼ ---
  // ===================================================================

  /// Menyimpan data yang di-edit dari halaman Admin B2B
  Future<void> updateAdminTaskDetails(
    String receiptNumber,
    List<Map<String, dynamic>> itemsData,
  ) async {
    // 'itemsData' adalah List<Map> yang kita kirim dari halaman edit.
    // [
    //   {
    //     'original_sku': 'SKU123',
    //     'new_sku': 'SKU123-MODIFIED',
    //     'new_packing_numbers': 'P01, P02', // Ini adalah string
    //     'new_packing_qtys': '5, 5',        // Ini adalah string
    //     // ... dan field lainnya
    //   },
    // ]

    try {
      // 1. Siapkan body request
      final body = {
        'receipt_number': receiptNumber, // No. Pesanan
        'items': itemsData, // List barang yang di-update
      };

      // 2. Panggil ApiService (mengikuti pola arsitektur Anda)
      //    PENTING: Anda perlu menambahkan fungsi 'updateAdminTaskDetails'
      //    di file 'api_service.dart' Anda (lihat langkah berikutnya).
      await _apiService.updateAdminTaskDetails(body);

      // 3. Jika berhasil
      debugPrint('Update data B2B berhasil untuk $receiptNumber.');
      // Tidak perlu notifyListeners() di sini, karena halaman detail
      // akan memanggil _fetchData() (yang memanggil refreshTaskDetail)
      // setelah kita kembali (pop) dari halaman edit.
    } catch (e) {
      // 4. Jika gagal
      debugPrint('Error saat mengirim data update B2B: $e');
      // Lemparkan error agar halaman edit bisa menampilkannya
      throw Exception('Gagal menyimpan data: $e');
    }
  }

  // ===================================================================
  // --- ▲▲▲ AKHIR DARI FUNGSI BARU ▲▲▲ ---
  // ===================================================================
}
