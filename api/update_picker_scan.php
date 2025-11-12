<?php
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST");
header("Content-Type: application/json");

// --- Koneksi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) { 
    die(json_encode(['status' => 'error', 'message' => 'Koneksi database gagal.'])); 
}

// --- Ambil Data dari Flutter App ---
$receipt_number_or_pick_id = $_POST['receipt_number'] ?? ''; 
$sku = $_POST['sku'] ?? '';
$user_id = $_POST['user_id'] ?? '';
$division = strtolower($_POST['division'] ?? '');

if (empty($receipt_number_or_pick_id) || empty($sku) || empty($user_id) || empty($division)) {
    echo json_encode(['status' => 'error', 'message' => 'Parameter tidak lengkap.']);
    exit();
}

$conn->begin_transaction();

try {
    if ($division === 'mp') {
        // --- LOGIKA BARU KHUSUS UNTUK PICKER MP ---
        $pick_id = $receipt_number_or_pick_id;
        
        $target_receipt_numbers = [];
        $sql_receipts = "SELECT receipt_number FROM picklists_mp WHERE pick_id = ?";
        $stmt_receipts = $conn->prepare($sql_receipts);
        $stmt_receipts->bind_param("s", $pick_id);
        $stmt_receipts->execute();
        $result_receipts = $stmt_receipts->get_result();
        while ($row = $result_receipts->fetch_assoc()) {
            $target_receipt_numbers[] = $row['receipt_number'];
        }
        $stmt_receipts->close();
        if (empty($target_receipt_numbers)) { throw new Exception("Pick ID tidak ditemukan."); }
        $receipt_list_str = "'" . implode("','", array_map([$conn, 'real_escape_string'], $target_receipt_numbers)) . "'";

        // --- PERBAIKAN LOGIKA UTAMA: Cek item biasa dulu ---
        
        // 1. Cek apakah SKU ini adalah ITEM BIASA di pesanan ini
        $is_regular_item_sql = "SELECT receipt_number, SUM(qty) as total_needed FROM items_mp WHERE sku = ? AND (parent_sku IS NULL OR parent_sku = '') AND receipt_number IN ($receipt_list_str) GROUP BY receipt_number LIMIT 1";
        $stmt_reg = $conn->prepare($is_regular_item_sql);
        $stmt_reg->bind_param("s", $sku);
        $stmt_reg->execute();
        $reg_item_result = $stmt_reg->get_result();
        $reg_item_data = $reg_item_result->fetch_assoc();
        $stmt_reg->close();
        
        $is_regular_item = ($reg_item_data && $reg_item_data['total_needed'] > 0);

        if ($is_regular_item) {
            // --- LOGIKA UNTUK ITEM BIASA ---
            $total_needed = $reg_item_data['total_needed'];
            $correct_receipt_number = $reg_item_data['receipt_number'];
            
            // Hitung yang sudah di-scan
            $scan_sql = "SELECT COUNT(id) as total_scanned FROM picking_details_mp WHERE pick_id = ? AND sku = ?";
            $stmt_scanned = $conn->prepare($scan_sql);
            $stmt_scanned->bind_param("ss", $pick_id, $sku);
            $stmt_scanned->execute();
            $total_scanned = (int)$stmt_scanned->get_result()->fetch_assoc()['total_scanned'];
            $stmt_scanned->close();

            if ($total_scanned >= $total_needed) { throw new Exception("Kuantitas SKU $sku sudah terpenuhi."); }
            
            // Catat ke log item biasa
            $log_sql = "INSERT INTO picking_details_mp (pick_id, receipt_number, sku, picker_id) VALUES (?, ?, ?, ?)";
            $log_stmt = $conn->prepare($log_sql);
            $log_stmt->bind_param("ssss", $pick_id, $correct_receipt_number, $sku, $user_id);
            $log_stmt->execute();
            $log_stmt->close();

        } else {
            // --- LOGIKA UNTUK KOMPONEN BUNDLE ---
            
            // 2. Jika bukan item biasa, cek apakah ini KOMPONEN BUNDLE di pesanan ini
            $comp_sql = "SELECT i.receipt_number, i.parent_sku, i.qty as bundle_qty, pb.quantity_in_bundle 
                         FROM items_mp i 
                         JOIN product_bundles_mp pb ON i.parent_sku = pb.parent_sku 
                         WHERE pb.component_sku = ? AND i.receipt_number IN ($receipt_list_str)";
            $stmt_comp = $conn->prepare($comp_sql);
            $stmt_comp->bind_param("s", $sku);
            $stmt_comp->execute();
            $comp_result = $stmt_comp->get_result();

            if ($comp_result->num_rows == 0) {
                throw new Exception("SKU $sku tidak ditemukan di pesanan ini.");
            }

            // Hitung total komponen yang dibutuhkan
            $total_needed = 0;
            $parent_sku_for_log = null;
            $receipt_for_log = null;
            while($comp_row = $comp_result->fetch_assoc()){
                $total_needed += (int)$comp_row['bundle_qty'] * (int)$comp_row['quantity_in_bundle'];
                if (!$parent_sku_for_log) $parent_sku_for_log = $comp_row['parent_sku'];
                if (!$receipt_for_log) $receipt_for_log = $comp_row['receipt_number'];
            }

            // Hitung total komponen yang sudah di-scan
            $comp_scanned_sql = "SELECT COUNT(id) as total_scanned FROM bundle_details_mp WHERE pick_id = ? AND component_sku = ?";
            $stmt_scanned = $conn->prepare($comp_scanned_sql);
            $stmt_scanned->bind_param("ss", $pick_id, $sku);
            $stmt_scanned->execute();
            $total_scanned = (int)$stmt_scanned->get_result()->fetch_assoc()['total_scanned'];
            $stmt_scanned->close();
            
            if ($total_scanned >= $total_needed) { throw new Exception("Kuantitas komponen $sku sudah terpenuhi."); }

            // Catat ke log bundle
            $log_sql = "INSERT INTO bundle_details_mp (pick_id, receipt_number, parent_sku, component_sku, user_id, role) VALUES (?, ?, ?, ?, ?, 'picker')";
            $log_stmt = $conn->prepare($log_sql);
            $log_stmt->bind_param("sssss", $pick_id, $receipt_for_log, $parent_sku_for_log, $sku, $user_id);
            $log_stmt->execute();
            $log_stmt->close();
        }
        
        // Update picker_id dan waktu mulai di picklists_mp
        $sql_picklist = "UPDATE picklists_mp SET picker_id = IF(picker_id IS NULL, ?, picker_id),
                        picking_started_at = IF(picking_started_at IS NULL, NOW(), picking_started_at)
                        WHERE pick_id = ?";
        $stmt_picklist = $conn->prepare($sql_picklist);
        $stmt_picklist->bind_param("ss", $user_id, $pick_id);
        $stmt_picklist->execute();
        $stmt_picklist->close();

    } else {
        // --- LOGIKA LAMA UNTUK PICKER B2B (TIDAK DIUBAH) ---
        $receipt_number = $receipt_number_or_pick_id;
        
        $sql_item = "SELECT qty, qty_scan FROM items_b2b WHERE receipt_number = ? AND sku = ? FOR UPDATE";
        $stmt_item = $conn->prepare($sql_item);
        $stmt_item->bind_param("ss", $receipt_number, $sku);
        $stmt_item->execute();
        $item_result = $stmt_item->get_result();
        if ($item_result->num_rows == 0) { throw new Exception("SKU tidak ditemukan."); }
        $item_data = $item_result->fetch_assoc();
        if ($item_data['qty_scan'] >= $item_data['qty']) { throw new Exception("Kuantitas Picker untuk SKU ini sudah terpenuhi."); }
        $stmt_item->close();

        $log_sql = "INSERT INTO picking_details_b2b (receipt_number, sku, picker_id) VALUES (?, ?, ?)";
        $log_stmt = $conn->prepare($log_sql);
        $log_stmt->bind_param("sss", $receipt_number, $sku, $user_id);
        $log_stmt->execute();
        $log_stmt->close();

        $sql_update_item = "UPDATE items_b2b SET qty_scan = qty_scan + 1,
                            first_scan_time = IF(first_scan_time IS NULL, NOW(), first_scan_time),
                            last_scan_time = IF(qty_scan + 1 = qty, NOW(), last_scan_time)
                            WHERE `receipt_number` = ? AND `sku` = ?";
        $stmt_update_item = $conn->prepare($sql_update_item);
        $stmt_update_item->bind_param("ss", $receipt_number, $sku);
        $stmt_update_item->execute();
        $stmt_update_item->close();
        
        $sql_picklist = "UPDATE picklists_b2b SET picker_id = IF(picker_id IS NULL, ?, picker_id),
                        picking_started_at = IF(picking_started_at IS NULL, NOW(), picking_started_at)
                        WHERE receipt_number = ?";
        $stmt_picklist = $conn->prepare($sql_picklist);
        $stmt_picklist->bind_param("ss", $user_id, $receipt_number);
        $stmt_picklist->execute();
        $stmt_picklist->close();
    }
    
    $conn->commit();
    echo json_encode(['status' => 'success', 'message' => 'Data picker berhasil disimpan.']);

} catch (Exception $e) {
    $conn->rollback();
    echo json_encode(['status' => 'error', 'message' => $e->getMessage()]);
}

$conn->close();
?>