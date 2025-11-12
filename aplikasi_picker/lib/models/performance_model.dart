// File: lib/models/performance_model.dart

class PickerPerformance {
  final String name;
  final int totalQty;
  final int totalSeconds;

  PickerPerformance({
    required this.name,
    required this.totalQty,
    required this.totalSeconds,
  });

  factory PickerPerformance.fromJson(Map<String, dynamic> json) {
    return PickerPerformance(
      name: json['picker_name'] ?? 'Tanpa Nama',
      totalQty: int.tryParse(json['total_qty']?.toString() ?? '0') ?? 0,
      totalSeconds: int.tryParse(json['total_seconds']?.toString() ?? '0') ?? 0,
    );
  }
}

class CheckerPerformance {
  final String name;
  final int
  totalQty; // <<== PASTIKAN INI ADALAH 'totalQty', BUKAN 'totalPesanan'
  final int totalSeconds;

  CheckerPerformance({
    required this.name,
    required this.totalQty,
    required this.totalSeconds,
  });

  factory CheckerPerformance.fromJson(Map<String, dynamic> json) {
    return CheckerPerformance(
      name: json['checker_name'] ?? 'Tanpa Nama',
      totalQty:
          int.tryParse(json['total_qty']?.toString() ?? '0') ??
          0, // <<== PASTIKAN KEY INI 'total_qty'
      totalSeconds: int.tryParse(json['total_seconds']?.toString() ?? '0') ?? 0,
    );
  }
}
