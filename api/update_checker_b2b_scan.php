<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *'); // Sesuaikan jika perlu untuk produksi
header('Access-Control-Allow-Methods: POST, OPTIONS'); // Izinkan OPTIONS untuk preflight
header('Access-Control-Allow-Headers: Content-Type');

// Handle preflight request (OPTIONS)
if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    http_response_code(200);
    exit();
}

// Tampilkan error untuk debugging
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root"; // GANTI DENGAN USERNAME DB ANDA
$db_pass = "";     // GANTI DENGAN PASSWORD DB ANDA
$db_name = "picker_db"; // GANTI DENGAN NAMA DB ANDA

// --- PERBAIKAN: Gunakan variabel yang benar ---
$conn = new mysqli($host, $db_user, $db_pass, $db_name);

if ($conn->connect_error) {
    echo json_encode(['status' => 'error', 'message' => 'Koneksi database gagal: ' . $conn->connect_error]);
    // Jangan gunakan die() agar header JSON tetap terkirim
    exit();
}

// --- Ambil Data dari Flutter App ---
$receipt_number = $_POST['receipt_number'] ?? '';
$sku = $_POST['sku'] ?? '';
$no_packing = $_POST['no_packing'] ?? ''; // Untuk B2B, ini wajib
$checker_id = $_POST['user_id'] ?? '';
// $division tidak diperlukan lagi karena file ini khusus B2B

// Validasi dasar
if (empty($receipt_number) || empty($sku) || empty($checker_id) || empty($no_packing)) {
    echo json_encode(['status' => 'error', 'message' => 'Parameter tidak lengkap (No. Resi, SKU, User ID, No. Packing wajib diisi).']);
    $conn->close();
    exit();
}

// Mulai transaksi
$conn->begin_transaction();

try {
    // --- LOGIKA KHUSUS B2B ---

    // 1. Ambil data item saat ini dari items_b2b untuk validasi
    $sql_item = "SELECT qty, qty_scan_checker, first_scan_time FROM items_b2b WHERE receipt_number = ? AND sku = ? FOR UPDATE";
    $stmt_item = $conn->prepare($sql_item);
    if ($stmt_item === false) { throw new Exception("Prepare statement item gagal: " . $conn->error); } // Cek prepare
    $stmt_item->bind_param("ss", $receipt_number, $sku);
    if (!$stmt_item->execute()) { throw new Exception("Execute statement item gagal: " . $stmt_item->error); } // Cek execute
    $item_result = $stmt_item->get_result();

    if ($item_result->num_rows == 0) {
        throw new Exception("SKU '$sku' tidak ditemukan di pesanan '$receipt_number'.");
    }

    $item_data = $item_result->fetch_assoc();
    $qty_needed = (int)$item_data['qty']; // Pastikan integer
    $current_scan = (int)$item_data['qty_scan_checker']; // Pastikan integer

    // 2. Cek apakah kuantitas sudah terpenuhi
    if ($current_scan >= $qty_needed) {
        throw new Exception("Kuantitas untuk SKU '$sku' sudah terpenuhi.");
    }
    $stmt_item->close(); // Tutup statement setelah selesai

    // 3. Log ke checking_details_b2b (Periksa nama tabel dan kolom!)
    // Pastikan tabelnya memang 'checking_details_b2b'
    $log_sql = "INSERT INTO checking_details_b2b (receipt_number, sku, no_packing, checker_id) VALUES (?, ?, ?, ?)";
    $log_stmt = $conn->prepare($log_sql);
    if ($log_stmt === false) { throw new Exception("Prepare statement log gagal: " . $conn->error); } // Cek prepare
    $log_stmt->bind_param("ssss", $receipt_number, $sku, $no_packing, $checker_id);
    if (!$log_stmt->execute()) { throw new Exception("Execute statement log gagal: " . $log_stmt->error); } // Cek execute
    $log_stmt->close();

    // 4. Tentukan apakah perlu update waktu scan
    $set_first_scan = ($item_data['first_scan_time'] === null);
    $set_last_scan = (($current_scan + 1) == $qty_needed);

    // 5. Update tabel items_b2b
    $sql_update_item = "UPDATE items_b2b SET qty_scan_checker = qty_scan_checker + 1";
    if ($set_first_scan) { $sql_update_item .= ", first_scan_time = NOW()"; }
    if ($set_last_scan) { $sql_update_item .= ", last_scan_time = NOW()"; }
    $sql_update_item .= " WHERE receipt_number = ? AND sku = ?";

    $stmt_update_item = $conn->prepare($sql_update_item);
     if ($stmt_update_item === false) { throw new Exception("Prepare statement update item gagal: " . $conn->error); } // Cek prepare
    $stmt_update_item->bind_param("ss", $receipt_number, $sku);
    if (!$stmt_update_item->execute()) { throw new Exception("Execute statement update item gagal: " . $stmt_update_item->error); } // Cek execute
    $stmt_update_item->close();

    // 6. Update atau Insert ke tabel packing_details (Periksa nama tabel & kolom!)
    // Pastikan PRIMARY KEY atau UNIQUE KEY mencakup (receipt_number, sku, no_packing) agar ON DUPLICATE KEY berfungsi
    $sql_packing = "INSERT INTO packing_details (receipt_number, sku, qty_packed, no_packing, checker_id) VALUES (?, ?, 1, ?, ?)
                    ON DUPLICATE KEY UPDATE qty_packed = qty_packed + 1";
    $stmt_packing = $conn->prepare($sql_packing);
    if ($stmt_packing === false) { throw new Exception("Prepare statement packing gagal: " . $conn->error); } // Cek prepare
    $stmt_packing->bind_param("ssss", $receipt_number, $sku, $no_packing, $checker_id);
    if (!$stmt_packing->execute()) { throw new Exception("Execute statement packing gagal: " . $stmt_packing->error); } // Cek execute
    $stmt_packing->close();

    // 7. Update checker_id di tabel picklists_b2b (jika belum ada)
    $sql_picklist = "UPDATE picklists_b2b SET checker_id = ? WHERE receipt_number = ? AND checker_id IS NULL";
    $stmt_picklist = $conn->prepare($sql_picklist);
    if ($stmt_picklist === false) { throw new Exception("Prepare statement picklist gagal: " . $conn->error); } // Cek prepare
    $stmt_picklist->bind_param("ss", $checker_id, $receipt_number);
    if (!$stmt_picklist->execute()) { throw new Exception("Execute statement picklist gagal: " . $stmt_picklist->error); } // Cek execute
    $stmt_picklist->close();

    // Jika semua berhasil, commit transaksi
    $conn->commit();
    echo json_encode(['status' => 'success', 'message' => 'Data checker B2B berhasil disimpan.']);

} catch (Exception $e) {
    // Jika ada error, batalkan semua perubahan
    $conn->rollback();
    // Kirim pesan error yang lebih spesifik
    echo json_encode(['status' => 'error', 'message' => $e->getMessage()]);
}

$conn->close();
?>