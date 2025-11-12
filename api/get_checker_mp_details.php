<?php
// File: get_checker_mp_details.php
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) { die(json_encode(['error' => 'Koneksi Gagal: ' . $conn->connect_error])); }

$pick_id = $_GET['pick_id'] ?? '';
if (empty($pick_id)) {
    echo json_encode(['error' => 'Pick ID tidak disediakan.']);
    exit();
}

$picklists_table = "picklists_mp";
$items_table = "items_mp";

// 1. Ambil semua receipt_number untuk pick_id ini
$receipts_sql = "SELECT receipt_number FROM $picklists_table WHERE pick_id = ?";
$stmt_receipts = $conn->prepare($receipts_sql);
$stmt_receipts->bind_param("s", $pick_id);
$stmt_receipts->execute();
$result_receipts = $stmt_receipts->get_result();

$receipt_numbers_for_query = [];
while($receipt_row = $result_receipts->fetch_assoc()) {
    $receipt_numbers_for_query[] = "'" . $conn->real_escape_string($receipt_row['receipt_number']) . "'";
}
$stmt_receipts->close();

if (empty($receipt_numbers_for_query)) {
    echo json_encode([]); // Tidak ada item
    exit();
}

// 2. Ambil semua item mentah (TIDAK DIAGREGASI)
$items_sql = "SELECT * FROM $items_table WHERE receipt_number IN (" . implode(',', $receipt_numbers_for_query) . ")";
$items_result = $conn->query($items_sql);

$raw_items = [];
if ($items_result && $items_result->num_rows > 0) {
    while($item_row = $items_result->fetch_assoc()) {
        // Ambil detail komponen bundle
        if (!empty($item_row['parent_sku'])) {
            $comp_sql = "SELECT * FROM product_bundles_mp WHERE parent_sku = ?";
            $comp_stmt = $conn->prepare($comp_sql);
            $comp_stmt->bind_param("s", $item_row['parent_sku']);
            $comp_stmt->execute();
            $comp_result = $comp_stmt->get_result();
            $components = [];
            while($comp_row = $comp_result->fetch_assoc()) {
                // Hitung qty_scan terpisah untuk picker dan checker
                $scan_sql_picker = "SELECT COUNT(id) as total_scan FROM bundle_details_mp WHERE pick_id = ? AND component_sku = ? AND role = 'picker'";
                $stmt_scan_picker = $conn->prepare($scan_sql_picker);
                $stmt_scan_picker->bind_param("ss", $pick_id, $comp_row['component_sku']);
                $stmt_scan_picker->execute();
                $comp_row['qty_scan'] = (int)$stmt_scan_picker->get_result()->fetch_assoc()['total_scan'];
                $stmt_scan_picker->close();

                $scan_sql_checker = "SELECT COUNT(id) as total_scan FROM bundle_details_mp WHERE pick_id = ? AND component_sku = ? AND role = 'checker'";
                $stmt_scan_checker = $conn->prepare($scan_sql_checker);
                $stmt_scan_checker->bind_param("ss", $pick_id, $comp_row['component_sku']);
                $stmt_scan_checker->execute();
                $comp_row['qty_scan_checker'] = (int)$stmt_scan_checker->get_result()->fetch_assoc()['total_scan'];
                $stmt_scan_checker->close();

                $components[] = $comp_row;
            }
            $item_row['components'] = $components;
            $comp_stmt->close();
        } else {
            // Hitung qty_scan terpisah untuk item biasa
            $scan_sql_picker = "SELECT COUNT(id) as total_scan FROM picking_details_mp WHERE pick_id = ? AND sku = ?";
            $stmt_scan_picker = $conn->prepare($scan_sql_picker);
            $stmt_scan_picker->bind_param("ss", $pick_id, $item_row['sku']);
            $stmt_scan_picker->execute();
            $item_row['qty_scan'] = (int)$stmt_scan_picker->get_result()->fetch_assoc()['total_scan'];
            $stmt_scan_picker->close();

            $scan_sql_checker = "SELECT COUNT(id) as total_scan FROM checking_details_mp WHERE pick_id = ? AND sku = ?";
            $stmt_scan_checker = $conn->prepare($scan_sql_checker);
            $stmt_scan_checker->bind_param("ss", $pick_id, $item_row['sku']);
            $stmt_scan_checker->execute();
            $item_row['qty_scan_checker'] = (int)$stmt_scan_checker->get_result()->fetch_assoc()['total_scan'];
            $stmt_scan_checker->close();
        }
        $raw_items[] = $item_row;
    }
}

echo json_encode($raw_items);
$conn->close();
?>