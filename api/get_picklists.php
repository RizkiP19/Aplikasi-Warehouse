<?php
// Header untuk izin CORS dan tipe konten JSON
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
// -----------------------------

$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    echo json_encode(['error' => 'Koneksi Gagal: ' . $conn->connect_error]);
    exit();
}

// Ambil divisi pengguna dari parameter GET
$user_division = strtolower($_GET['division'] ?? '');

if ($user_division !== 'b2b' && $user_division !== 'mp') {
    echo json_encode([]); // Kirim array kosong jika divisi tidak valid
    exit();
}

$picklists = array();

if ($user_division === 'mp') {
    // --- LOGIKA AGREGRASI KHUSUS UNTUK MP ---
    // (Kode MP Anda tidak diubah)
    $picklists_table = "picklists_mp";
    $items_table = "items_mp";
    
    // 1. Ambil semua pick_id yang unik (TIDAK BERUBAH)
    $sql_pick_ids = "SELECT DISTINCT pick_id, MIN(created_at) as created_at FROM $picklists_table WHERE status != 'selesai' GROUP BY pick_id ORDER BY created_at DESC";
    $result_pick_ids = $conn->query($sql_pick_ids);

    if ($result_pick_ids === false) {
        echo json_encode(['error' => 'Query MP pick_id gagal: ' . $conn->error]);
        $conn->close();
        exit();
    }

    if ($result_pick_ids->num_rows > 0) {
        while($pick_id_row = $result_pick_ids->fetch_assoc()) {
            $pick_id = $pick_id_row['pick_id'];
            
            // 2. Ambil semua receipt_number (TIDAK BERUBAH)
            $receipts_sql = "SELECT receipt_number, picker_id FROM $picklists_table WHERE pick_id = ?";
            $stmt_receipts = $conn->prepare($receipts_sql);
            $stmt_receipts->bind_param("s", $pick_id);
            $stmt_receipts->execute();
            $result_receipts = $stmt_receipts->get_result();
            
            $receipt_numbers_for_query = [];
            $picker_id = null;
            while($receipt_row = $result_receipts->fetch_assoc()) {
                $receipt_numbers_for_query[] = "'" . $conn->real_escape_string($receipt_row['receipt_number']) . "'";
                if (!$picker_id) $picker_id = $receipt_row['picker_id'];
            }
            $stmt_receipts->close();

            if (empty($receipt_numbers_for_query)) continue;

            // 3. Ambil semua item dari semua receipt_number tersebut
            $items_sql = "SELECT * FROM $items_table WHERE receipt_number IN (" . implode(',', $receipt_numbers_for_query) . ")";
            $items_result = $conn->query($items_sql);
            
            $aggregated_items = [];
            $raw_items_for_checker = []; 
            
            if ($items_result && $items_result->num_rows > 0) {
                while($item_row = $items_result->fetch_assoc()) {
                    
                    if (!empty($item_row['parent_sku'])) {
                        $comp_sql = "SELECT * FROM product_bundles_mp WHERE parent_sku = ?";
                        $stmt_comp = $conn->prepare($comp_sql);
                        $stmt_comp->bind_param("s", $item_row['parent_sku']);
                        $stmt_comp->execute();
                        $comp_result = $stmt_comp->get_result();
                        $components = [];
                        while($comp_row = $comp_result->fetch_assoc()) {
                            $components[] = $comp_row;
                        }
                        $item_row['components'] = $components; // Tambahkan data komponen ke item
                        $stmt_comp->close();
                    }
                    $raw_items_for_checker[] = $item_row; 
                    if (!empty($item_row['parent_sku'])) {
                        // Jika ini item bundle, pecah menjadi komponen
                        $comp_sql = "SELECT * FROM product_bundles_mp WHERE parent_sku = ?";
                        $stmt_comp = $conn->prepare($comp_sql);
                        $stmt_comp->bind_param("s", $item_row['parent_sku']);
                        $stmt_comp->execute();
                        $result_comp = $stmt_comp->get_result();
                        while($comp_row = $result_comp->fetch_assoc()) {
                            $sku = $comp_row['component_sku'];
                            
                            $qty_to_add = (int)$item_row['qty'] * (int)$comp_row['quantity_in_bundle'];
                            
                            if (isset($aggregated_items[$sku])) {
                                $aggregated_items[$sku]['qty'] += $qty_to_add;
                            } else {
                                $scan_sql = "SELECT COUNT(id) as total_scan FROM bundle_details_mp WHERE pick_id = ? AND component_sku = ?";
                                $stmt_scan = $conn->prepare($scan_sql);
                                $stmt_scan->bind_param("ss", $pick_id, $sku);
                                $stmt_scan->execute();
                                $qty_scan = (int)$stmt_scan->get_result()->fetch_assoc()['total_scan'];
                                $stmt_scan->close();

                                $aggregated_items[$sku] = [
                                    'sku' => $sku, 
                                    'description' => $comp_row['bundle_description'], 
                                    'variation' => $item_row['variation'], 
                                    'lokasi' => $item_row['location'], 
                                    'qty' => $qty_to_add, 
                                    'qty_scan' => $qty_scan, 
                                    'parent_sku' => null,
                                    'receipt_number' => $item_row['receipt_number']
                                ];
                            }
                        }
                        $stmt_comp->close();
                    } else { // Jika ini item biasa
                        $sku = $item_row['sku'];
                        if (isset($aggregated_items[$sku])) {
                            $aggregated_items[$sku]['qty'] += (int)$item_row['qty'];
                        } else {
                             $scan_sql = "SELECT COUNT(id) as total_scan FROM picking_details_mp WHERE pick_id = ? AND sku = ?";
                             $stmt_scan = $conn->prepare($scan_sql);
                             $stmt_scan->bind_param("ss", $pick_id, $sku);
                             $stmt_scan->execute();
                             $item_row['qty_scan'] = (int)$stmt_scan->get_result()->fetch_assoc()['total_scan'];
                             $stmt_scan->close();
                            
                             $item_row['qty'] = (int)$item_row['qty'];
                             $aggregated_items[$sku] = $item_row;
                        }
                    }
                }
            }
            
            // Ambil nama user
            $picker_name = null;
            if ($picker_id) {
                $user_sql = "SELECT name FROM users WHERE account_id = ?";
                $user_stmt = $conn->prepare($user_sql);
                $user_stmt->bind_param("s", $picker_id);
                $user_stmt->execute();
                if($user_name_row = $user_stmt->get_result()->fetch_assoc()){
                    $picker_name = $user_name_row['name'];
                }
                $user_stmt->close();
            }

            // Gabungkan menjadi satu tugas
            $picklists[] = [
                'pick_id' => $pick_id,
                'receipt_number' => $pick_id, 
                'created_at' => $pick_id_row['created_at'],
                'picker_name' => $picker_name,
                'checker_name' => null,
                'packer_name' => null,
                'status' => 'baru',
                'items' => array_values($aggregated_items),
                'packing_associations' => [], 
                'unassigned_packing_numbers' => [], 
                'all_packing_numbers' => []
            ];
        }
    }
} else {
    // --- LOGIKA STANDAR UNTUK B2B (DENGAN PERBAIKAN) ---
    $picklists_table = "picklists_b2b";
    $items_table = "items_b2b";

    $sql = "SELECT p.receipt_number, p.pick_id, p.picker_id, p.checker_id, p.status, p.created_at,
                picker.name as picker_name, checker.name as checker_name
            FROM $picklists_table p
            LEFT JOIN users picker ON p.picker_id = picker.account_id
            LEFT JOIN users checker ON p.checker_id = checker.account_id
            ORDER BY p.created_at DESC";
    $result = $conn->query($sql);

    if ($result === false) {
        echo json_encode(['error' => 'Query utama B2B gagal: ' . $conn->error]);
        $conn->close();
        exit();
    }

    if ($result->num_rows > 0) {
        while($row = $result->fetch_assoc()) {
            $receipt_number = $row['receipt_number'];
            $items = array();
            $items_sql = "SELECT * FROM $items_table WHERE receipt_number = ?";
            $items_stmt = $conn->prepare($items_sql);
            if ($items_stmt) {
                $items_stmt->bind_param("s", $receipt_number);
                $items_stmt->execute();
                $items_result = $items_stmt->get_result();
                if ($items_result && $items_result->num_rows > 0) {
                    while($item_row = $items_result->fetch_assoc()) {
                        $items[] = $item_row;
                    }
                }
                $items_stmt->close();
            }
            
            $row['packer_name'] = null;
            $packing_associations = [];
            $unassigned_packing_numbers = [];
            $all_packing_numbers = [];
            $sku_to_packing_details_map = [];

            // Ambil nama Packer akurat dari riwayat `packing_details`
            $packer_name_from_details = null;
            $packer_id_sql = "SELECT packer_id FROM packing_details WHERE receipt_number = ? AND packer_id IS NOT NULL AND packer_id != '' LIMIT 1";
            $packer_id_stmt = $conn->prepare($packer_id_sql);
            if($packer_id_stmt) {
                $packer_id_stmt->bind_param("s", $receipt_number);
                $packer_id_stmt->execute();
                $packer_id_result = $packer_id_stmt->get_result();
                if ($packer_id_row = $packer_id_result->fetch_assoc()) {
                    $packer_id = $packer_id_row['packer_id'];
                    if ($packer_id) {
                        $user_sql = "SELECT name FROM users WHERE account_id = ?";
                        $user_stmt = $conn->prepare($user_sql);
                        if($user_stmt){
                            $user_stmt->bind_param("s", $packer_id);
                            $user_stmt->execute();
                            $user_result = $user_stmt->get_result();
                            if ($user_row = $user_result->fetch_assoc()) {
                                $packer_name_from_details = $user_row['name'];
                            }
                            $user_stmt->close();
                        }
                    }
                }
                $packer_id_stmt->close();
            }
            $row['packer_name'] = $packer_name_from_details;

            // Ambil semua detail packing yang relevan, termasuk qty_packed
            $packing_sql = "SELECT sku, no_packing, no_ctn, qty_packed FROM packing_details WHERE receipt_number = ? AND no_packing IS NOT NULL AND no_packing != ''";
            $packing_stmt = $conn->prepare($packing_sql);
            if($packing_stmt){
                $packing_stmt->bind_param("s", $receipt_number);
                $packing_stmt->execute();
                $packing_result = $packing_stmt->get_result();
                if ($packing_result && $packing_result->num_rows > 0) {
                    while($packing_row = $packing_result->fetch_assoc()) {
                        $sku = $packing_row['sku'];
                        $packing = $packing_row['no_packing'];
                        $ctn = $packing_row['no_ctn'];
                        
                        // Pastikan array untuk SKU ini ada
                        if (!isset($sku_to_packing_details_map[$sku])) {
                            $sku_to_packing_details_map[$sku] = [];
                        }
                        
                        // =======================================================
                        // === INILAH PERBAIKANNYA ===
                        // =======================================================
                        // Hapus pengecekan '$is_duplicate'
                        // Langsung tambahkan semua data mentah apa adanya
                        $sku_to_packing_details_map[$sku][] = [
                            'packing_number' => $packing,
                            'packed_qty' => (int)$packing_row['qty_packed'] // Pastikan integer
                        ];
                        // =======================================================
                        // === AKHIR PERBAIKAN ===
                        // =======================================================
                        
                        // Sisa logika Anda untuk asosiasi (ini sudah benar)
                        if (!in_array($packing, $all_packing_numbers)) $all_packing_numbers[] = $packing;
                        
                        if ($ctn === null || $ctn === '') {
                            if (!in_array($packing, $unassigned_packing_numbers)) $unassigned_packing_numbers[] = $packing;
                        } else {
                            if (!isset($packing_associations[$ctn])) $packing_associations[$ctn] = [];
                            if (!in_array($packing, $packing_associations[$ctn])) $packing_associations[$ctn][] = $packing;
                        }
                    }
                }
                $packing_stmt->close();
            }

            // Masukkan data packing mentah yang sudah diperbaiki ke dalam item
            foreach ($items as $index => $item_data) {
                $sku = $item_data['sku'];
                $items[$index]['scanned_packing_details'] = $sku_to_packing_details_map[$sku] ?? [];
            }
            
            $row['items'] = $items;
            $row['packing_associations'] = $packing_associations;
            $row['unassigned_packing_numbers'] = $unassigned_packing_numbers;
            $row['all_packing_numbers'] = $all_packing_numbers;
            
            $picklists[] = $row;
        }
    }
}

echo json_encode($picklists);
$conn->close();
?>