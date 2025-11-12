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

// 1. Ambil dan validasi input
$receipt_number = $_GET['receipt_number'] ?? '';
if (empty($receipt_number)) {
    echo json_encode(['error' => 'Nomor Resi diperlukan.']);
    $conn->close();
    exit();
}

// 2. Siapkan response utama
$response = [];

// 3. Ambil data utama dari picklists_b2b
$sql_task = "
    SELECT 
        p.pick_id, 
        p.status, 
        p.created_at,
        picker.name as picker_name, 
        checker.name as checker_name
    FROM picklists_b2b p
    LEFT JOIN users picker ON p.picker_id = picker.account_id
    LEFT JOIN users checker ON p.checker_id = checker.account_id
    WHERE p.receipt_number = ?
    LIMIT 1
";
$stmt_task = $conn->prepare($sql_task);
$stmt_task->bind_param("s", $receipt_number);
$stmt_task->execute();
$task_result = $stmt_task->get_result();

if ($task_result->num_rows === 0) {
    echo json_encode(['error' => 'Data task tidak ditemukan.']);
    $stmt_task->close();
    $conn->close();
    exit();
}

$response = $task_result->fetch_assoc();
$response['receipt_number'] = $receipt_number; // Tambahkan receipt_number ke response
$stmt_task->close();


// 4. Ambil nama Packer dari tabel packing_details (seperti di skrip lama Anda)
$packer_name = null;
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
                    $packer_name = $user_row['name'];
                }
                $user_stmt->close();
            }
        }
    }
    $packer_id_stmt->close();
}
$response['packer_name'] = $packer_name;


// 5. Ambil semua item dari items_b2b
$items = [];
$items_sql = "SELECT * FROM items_b2b WHERE receipt_number = ?";
$items_stmt = $conn->prepare($items_sql);
$items_stmt->bind_param("s", $receipt_number);
$items_stmt->execute();
$items_result = $items_stmt->get_result();

if ($items_result && $items_result->num_rows > 0) {
    
    // Siapkan statement untuk mengambil detail packing MENTAH per SKU
    $packing_sql = "SELECT no_packing, qty_packed FROM packing_details WHERE receipt_number = ? AND sku = ?";
    $packing_stmt = $conn->prepare($packing_sql);
    
    while($item_row = $items_result->fetch_assoc()) {
        $current_sku = $item_row['sku'];
        
        // --- INI ADALAH PERBAIKAN UTAMA ---
        // Ambil SEMUA baris mentah dari packing_details untuk SKU ini
        $packing_stmt->bind_param("ss", $receipt_number, $current_sku);
        $packing_stmt->execute();
        $packing_result_raw = $packing_stmt->get_result();
        
        $scanned_packing_details = [];
        if ($packing_result_raw && $packing_result_raw->num_rows > 0) {
            while ($packing_raw_row = $packing_result_raw->fetch_assoc()) {
                $scanned_packing_details[] = [
                    'packing_number' => $packing_raw_row['no_packing'],
                    'packed_qty' => (int)$packing_raw_row['qty_packed']
                ];
            }
        }
        $item_row['scanned_packing_details'] = $scanned_packing_details;
        // --- AKHIR PERBAIKAN ---

        // (Opsional) Tambahkan logika bundle di sini jika B2B Anda punya bundle
        $item_row['components'] = []; 
        // $item_row['is_bundle'] = ... (cek dari item_row)
        // if($item_row['is_bundle']) { ... query ke product_bundles_b2b ... }

        $items[] = $item_row;
    }
    $packing_stmt->close();
}
$items_stmt->close();
$response['items'] = $items;


// 6. Ambil data Packer (Asosiasi CTN & List Packing)
$packing_associations = [];
$unassigned_packing_numbers = [];
$all_packing_numbers = [];
$assigned_packing_check = []; // Untuk membantu menghitung 'unassigned'

// Query untuk mendapatkan semua No. Packing unik
$all_pack_sql = "SELECT DISTINCT no_packing FROM packing_details WHERE receipt_number = ? AND no_packing IS NOT NULL AND no_packing != ''";
$all_pack_stmt = $conn->prepare($all_pack_sql);
$all_pack_stmt->bind_param("s", $receipt_number);
$all_pack_stmt->execute();
$all_pack_result = $all_pack_stmt->get_result();
while($pack_row = $all_pack_result->fetch_assoc()) {
    $all_packing_numbers[] = $pack_row['no_packing'];
}
$all_pack_stmt->close();
$response['all_packing_numbers'] = $all_packing_numbers;

// Query untuk membangun asosiasi CTN
$assoc_sql = "SELECT no_packing, no_ctn FROM packing_details WHERE receipt_number = ? AND no_packing IS NOT NULL AND no_packing != ''";
$assoc_stmt = $conn->prepare($assoc_sql);
$assoc_stmt->bind_param("s", $receipt_number);
$assoc_stmt->execute();
$assoc_result = $assoc_stmt->get_result();

while($assoc_row = $assoc_result->fetch_assoc()) {
    $packing = $assoc_row['no_packing'];
    $ctn = $assoc_row['no_ctn'];

    if ($ctn !== null && $ctn !== '') {
        // Masukkan ke asosiasi
        if (!isset($packing_associations[$ctn])) {
            $packing_associations[$ctn] = [];
        }
        if (!in_array($packing, $packing_associations[$ctn])) {
            $packing_associations[$ctn][] = $packing;
        }
        // Tandai sebagai 'assigned'
        $assigned_packing_check[$packing] = true;
    }
}
$assoc_stmt->close();
$response['packing_associations'] = $packing_associations;

// Tentukan 'unassigned'
foreach($all_packing_numbers as $packing) {
    if (!isset($assigned_packing_check[$packing])) {
        $unassigned_packing_numbers[] = $packing;
    }
}
$response['unassigned_packing_numbers'] = $unassigned_packing_numbers;


// 7. Kirim data JSON dan tutup koneksi
echo json_encode($response);
$conn->close();
?>