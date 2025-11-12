import 'pick_item_model.dart';

class Task {
  final String id;
  final String receiptNumber;
  double pickerProgress;
  double checkerProgress;
  final DateTime createdAt;
  final List<PickItem> items;

  // --- PROPERTI BARU ---
  String? pickerName;
  String? pickerEmail;
  String? checkerName;
  String? checkerEmail;
  DateTime? pickingCompletedAt;
  DateTime? checkingCompletedAt;
  // ----------------------

  Task({
    required this.id,
    required this.receiptNumber,
    this.pickerProgress = 0.0,
    this.checkerProgress = 0.0,
    required this.createdAt,
    required this.items,
    // Tambahkan properti baru (opsional di constructor)
    this.pickerName,
    this.pickerEmail,
    this.checkerName,
    this.checkerEmail,
    this.pickingCompletedAt,
    this.checkingCompletedAt,
  });
}
