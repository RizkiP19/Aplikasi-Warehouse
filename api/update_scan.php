<?php
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST, GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");

// --- Koneksi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
// -----------------------

if ($conn->connect_error) {
    die(json_encode(['status' => 'error', 'message' => 'Koneksi database gagal.']));
}

$receipt_number = $_POST['receipt_number'] ?? '';
$sku = $_POST['sku'] ?? '';
$type = $_POST['type'] ?? ''; // 'picker', 'checker', atau 'packer'
$user_id = $_POST['user_id'] ?? '';
$division = strtolower($_POST['division'] ?? '');
$new_qty = (int)($_POST['qty'] ?? 0); // Ambil jumlah baru dari Flutter

// Validasi dasar
if (empty($receipt_number) || empty($sku) || empty($type) || empty($user_id) || empty($division)) {
    echo json_encode(['status' => 'error', 'message' => 'Parameter tidak lengkap.']);
    exit();
}

// Tentukan nama tabel dan kolom berdasarkan divisi dan tipe
$items_table = "items_" . $division;
$picklists_table = "picklists_" . $division;
$qty_column = "";
$user_column = "";
$time_column = "";

switch ($type) {
    case 'picker':
        $qty_column = "qty_scan";
        $user_column = "picker_id";
        $time_column = "picking_started_at";
        break;
    case 'checker':
        $qty_column = "qty_scan_checker";
        $user_column = "checker_id";
        $time_column = "checking_started_at";
        break;
    case 'packer':
        $qty_column = "qty_scan_packer";
        $user_column = "packer_id";
        $time_column = "packing_started_at";
        break;
    default:
        echo json_encode(['status' => 'error', 'message' => 'Tipe scan tidak valid.']);
        exit();
}

$conn->begin_transaction();

try {
    // --- PERBAIKAN LOGIKA ---
    // Update jumlah scan ke nilai baru yang dikirim dari Flutter
    $stmt1 = $conn->prepare("UPDATE `$items_table` SET `$qty_column` = ? WHERE `receipt_number` = ? AND `sku` = ?");
    $stmt1->bind_param("iss", $new_qty, $receipt_number, $sku);
    $stmt1->execute();
    $stmt1->close();

    // Set user_id di tabel picklist jika belum ada
    $stmt2 = $conn->prepare("UPDATE `$picklists_table` SET `$user_column` = ? WHERE `receipt_number` = ? AND `$user_column` IS NULL");
    $stmt2->bind_param("ss", $user_id, $receipt_number);
    $stmt2->execute();
    $stmt2->close();
    
    // Set waktu mulai jika belum ada
    if (!empty($time_column)) {
        $stmt3 = $conn->prepare("UPDATE `$picklists_table` SET `$time_column` = NOW() WHERE `receipt_number` = ? AND `$time_column` IS NULL");
        $stmt3->bind_param("s", $receipt_number);
        $stmt3->execute();
        $stmt3->close();
    }
    
    $conn->commit();
    echo json_encode(['status' => 'success']);

} catch (Exception $e) {
    $conn->rollback();
    echo json_encode(['status' => 'error', 'message' => 'Error: ' . $e->getMessage()]);
}

$conn->close();
?>