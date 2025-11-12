<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST');
header('Access-Control-Allow-Headers: Content-Type');

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";

$conn = new mysqli($servername, $username, $password, $dbname);

if ($conn->connect_error) {
    echo json_encode(['status' => 'error', 'message' => 'Koneksi database gagal.']);
    die();
}

// --- Ambil Data dari Flutter App ---
$receipt_number = $_POST['receipt_number'] ?? '';
$sku = $_POST['sku'] ?? '';
$no_packing = $_POST['no_packing'] ?? ''; // Akan kosong untuk MP
$checker_id = $_POST['user_id'] ?? '';
$division = strtolower($_POST['division'] ?? ''); // Parameter baru yang penting

// Validasi dasar
if (empty($receipt_number) || empty($sku) || empty($checker_id) || empty($division)) {
    echo json_encode(['status' => 'error', 'message' => 'Parameter tidak lengkap (termasuk divisi).']);
    exit();
}

$conn->begin_transaction();

try {
    if ($division === 'b2b') {
        // --- LOGIKA B2B ANDA (TIDAK DIUBAH SAMA SEKALI) ---
        if (empty($no_packing)) {
            throw new Exception("Data tidak lengkap untuk B2B.");
        }

        // 1. Ambil data item saat ini dari items_b2b untuk validasi
        $sql_item = "SELECT qty, qty_scan_checker, first_scan_time FROM items_b2b WHERE receipt_number = ? AND sku = ? FOR UPDATE";
        $stmt_item = $conn->prepare($sql_item);
        $stmt_item->bind_param("ss", $receipt_number, $sku);
        $stmt_item->execute();
        $item_result = $stmt_item->get_result();

        if ($item_result->num_rows == 0) {
            throw new Exception("SKU tidak ditemukan di pesanan ini.");
        }

        $item_data = $item_result->fetch_assoc();
        $qty_needed = $item_data['qty'];
        $current_scan = $item_data['qty_scan_checker'];

        // 2. Cek apakah kuantitas sudah terpenuhi
        if ($current_scan >= $qty_needed) {
            throw new Exception("Kuantitas untuk SKU ini sudah terpenuhi.");
        }
        $stmt_item->close();

        // Log ke checking_details_b2b
        $log_sql = "INSERT INTO checking_details_b2b (receipt_number, sku, no_packing, checker_id) VALUES (?, ?, ?, ?)";
        $log_stmt = $conn->prepare($log_sql);
        $log_stmt->bind_param("ssss", $receipt_number, $sku, $no_packing, $checker_id);
        $log_stmt->execute();
        $log_stmt->close();

        // 3. Tentukan apakah perlu update waktu scan
        $set_first_scan = ($item_data['first_scan_time'] === null);
        $set_last_scan = (($current_scan + 1) == $qty_needed);

        // 4. Update tabel items_b2b
        $sql_update_item = "UPDATE items_b2b SET qty_scan_checker = qty_scan_checker + 1";
        if ($set_first_scan) { $sql_update_item .= ", first_scan_time = NOW()"; }
        if ($set_last_scan) { $sql_update_item .= ", last_scan_time = NOW()"; }
        $sql_update_item .= " WHERE receipt_number = ? AND sku = ?";
        
        $stmt_update_item = $conn->prepare($sql_update_item);
        $stmt_update_item->bind_param("ss", $receipt_number, $sku);
        $stmt_update_item->execute();
        $stmt_update_item->close();

        // 5. Update atau Insert ke tabel packing_details
        $sql_packing = "INSERT INTO packing_details (receipt_number, sku, qty_packed, no_packing, checker_id) VALUES (?, ?, 1, ?, ?)
                        ON DUPLICATE KEY UPDATE qty_packed = qty_packed + 1";
        $stmt_packing = $conn->prepare($sql_packing);
        $stmt_packing->bind_param("ssss", $receipt_number, $sku, $no_packing, $checker_id);
        $stmt_packing->execute();
        $stmt_packing->close();

        // 6. Update checker_id di tabel picklists_b2b
        $sql_picklist = "UPDATE picklists_b2b SET checker_id = ? WHERE receipt_number = ? AND checker_id IS NULL";
        $stmt_picklist = $conn->prepare($sql_picklist);
        $stmt_picklist->bind_param("ss", $checker_id, $receipt_number);
        $stmt_picklist->execute();
        $stmt_picklist->close();

    } else {
        // --- LOGIKA BARU UNTUK DIVISI MP ---
        $items_table = "items_mp";
        $picklists_table = "picklists_mp";

        // 1. Ambil data item saat ini dari items_mp untuk validasi
        $sql_item = "SELECT qty, qty_scan_checker FROM $items_table WHERE receipt_number = ? AND sku = ? FOR UPDATE";
        $stmt_item = $conn->prepare($sql_item);
        $stmt_item->bind_param("ss", $receipt_number, $sku);
        $stmt_item->execute();
        $item_result = $stmt_item->get_result();

        if ($item_result->num_rows == 0) {
            throw new Exception("SKU tidak ditemukan di pesanan MP ini.");
        }
        $item_data = $item_result->fetch_assoc();
        if ($item_data['qty_scan_checker'] >= $item_data['qty']) {
            throw new Exception("Kuantitas Checker untuk SKU ini sudah terpenuhi.");
        }
        $stmt_item->close();

        // 2. Catat setiap scan ke tabel log checking_details_mp
        $log_sql = "INSERT INTO checking_details_mp (receipt_number, sku, checker_id) VALUES (?, ?, ?)";
        $log_stmt = $conn->prepare($log_sql);
        $log_stmt->bind_param("sss", $receipt_number, $sku, $checker_id);
        $log_stmt->execute();
        $log_stmt->close();
        
        // 3. Update tabel items_mp
        $sql_update_item = "UPDATE $items_table SET qty_scan_checker = qty_scan_checker + 1 WHERE receipt_number = ? AND sku = ?";
        $stmt_update_item = $conn->prepare($sql_update_item);
        $stmt_update_item->bind_param("ss", $receipt_number, $sku);
        $stmt_update_item->execute();
        $stmt_update_item->close();

        // 4. Update checker_id dan waktu mulai di tabel picklists_mp
        $sql_picklist = "UPDATE $picklists_table SET checker_id = IF(checker_id IS NULL, ?, checker_id),
                        checking_started_at = IF(checking_started_at IS NULL, NOW(), checking_started_at)
                        WHERE receipt_number = ?";
        $stmt_picklist = $conn->prepare($sql_picklist);
        $stmt_picklist->bind_param("ss", $checker_id, $receipt_number);
        $stmt_picklist->execute();
        $stmt_picklist->close();
    }

    // Jika semua berhasil, commit transaksi
    $conn->commit();
    echo json_encode(['status' => 'success', 'message' => 'Data berhasil disimpan.']);

} catch (Exception $e) {
    // Jika ada error, batalkan semua perubahan
    $conn->rollback();
    echo json_encode(['status' => 'error', 'message' => $e->getMessage()]);
}

$conn->close();
?>