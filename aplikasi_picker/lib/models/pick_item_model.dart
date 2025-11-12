// lib/models/pick_item_model.dart
class PackingDetailInfo {
  final String packingNumber;
  final int packedQty;

  PackingDetailInfo({required this.packingNumber, required this.packedQty});

  factory PackingDetailInfo.fromJson(Map<String, dynamic> json) {
    return PackingDetailInfo(
      packingNumber: json['packing_number'] ?? '',
      packedQty: int.tryParse(json['packed_qty'].toString()) ?? 0,
    );
  }
}

/// Mewakili satu item komponen di dalam sebuah bundle (khusus divisi MP).
/// Data ini berasal dari tabel 'product_bundles_mp'.
class BundleComponent {
  final String componentSku;
  final String description;
  final String variation;
  final int qtyInBundle; // Jumlah komponen per 1 set bundle.
  int qtyScan;
  int qtyScanChecker;
  int qtyScanPacker;

  BundleComponent({
    required this.componentSku,
    required this.description,
    this.variation = '',
    required this.qtyInBundle,
    this.qtyScan = 0,
    this.qtyScanChecker = 0,
    this.qtyScanPacker = 0,
  });

  factory BundleComponent.fromJson(Map<String, dynamic> json) {
    return BundleComponent(
      componentSku: json['component_sku'] ?? '',
      description: json['description'] ?? '',
      variation: json['variation'] ?? '',
      qtyInBundle: int.tryParse(json['qty_in_bundle'].toString()) ?? 1,
      qtyScan: int.tryParse(json['qty_scan'].toString()) ?? 0,
      qtyScanChecker: int.tryParse(json['qty_scan_checker'].toString()) ?? 0,
      qtyScanPacker: int.tryParse(json['qty_scan_packer'].toString()) ?? 0,
    );
  }
}

/// Mewakili satu baris item dalam sebuah tugas picklist.
/// Bisa berupa SKU biasa, atau sebuah bundle (jika 'parent_sku' ada).
class PickItem {
  final String sku;
  final String description;
  final String variation;
  final int
  qty; // Untuk item biasa: jumlah item. Untuk bundle: jumlah set bundle.
  final String lokasi;
  final String receiptNumber;
  int qtyScan;
  int qtyScanChecker;
  int qtyScanPacker;

  final DateTime? firstScanTime;
  final DateTime? lastScanTime;

  // -- Logika Bundle (hanya untuk MP) --
  final String? parent_sku;
  List<BundleComponent> components;

  // -- Logika No. Packing (hanya untuk B2B) --
  List<String> scannedPackingNumbers;

  List<PackingDetailInfo> scannedPackingDetails;
  // Field lama untuk kompatibilitas jika masih ada
  final String? bundleSku;

  PickItem({
    required this.sku,
    required this.description,
    required this.variation,
    required this.qty,
    required this.lokasi,
    required this.receiptNumber,
    this.qtyScan = 0,
    this.qtyScanChecker = 0,
    this.qtyScanPacker = 0,
    this.firstScanTime,
    this.lastScanTime,
    this.parent_sku,
    this.components = const [],
    this.scannedPackingNumbers = const [],
    this.scannedPackingDetails = const [],
    this.bundleSku,
  });

  /// Helper untuk mengecek apakah item ini adalah bundle (khusus MP).
  bool get isBundle => parent_sku != null && parent_sku!.isNotEmpty;

  factory PickItem.fromJson(Map<String, dynamic> json) {
    List<PackingDetailInfo> packingDetails = [];
    if (json['scanned_packing_details'] != null &&
        json['scanned_packing_details'] is List) {
      packingDetails = (json['scanned_packing_details'] as List)
          .map((detail) => PackingDetailInfo.fromJson(detail))
          .toList();
    }

    return PickItem(
      sku: json['sku'] ?? '',
      description: json['description'] ?? '',
      variation: json['variation'] ?? '',
      qty: int.tryParse(json['qty'].toString()) ?? 0,
      lokasi: json['location'] ?? json['lokasi'] ?? '',
      receiptNumber: json['receipt_number'] ?? '',
      qtyScan: int.tryParse(json['qty_scan'].toString()) ?? 0,
      qtyScanChecker: int.tryParse(json['qty_scan_checker'].toString()) ?? 0,
      qtyScanPacker: int.tryParse(json['qty_scan_packer'].toString()) ?? 0,
      firstScanTime: json['first_scan_time'] != null
          ? DateTime.parse(json['first_scan_time'])
          : null,
      lastScanTime: json['last_scan_time'] != null
          ? DateTime.parse(json['last_scan_time'])
          : null,
      parent_sku: json['parent_sku'],
      bundleSku: json['bundle_sku'],

      // Memastikan `scannedPackingNumbers` selalu berupa list, tidak pernah null
      scannedPackingNumbers: json['scanned_packing_numbers'] != null
          ? List<String>.from(json['scanned_packing_numbers'])
          : [],

      // Catatan: 'components' tidak diisi di sini karena akan diisi
      // secara dinamis oleh PicklistProvider setelah mengambil data dari API lain.
      scannedPackingDetails: packingDetails,
    );
  }
}
