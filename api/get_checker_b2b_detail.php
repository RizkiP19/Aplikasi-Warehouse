<?php
// Header CORS dan Tipe Konten
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Konfigurasi Database (Sama seperti get_picklists.php) ---
$host = "localhost";
$db_user = "root"; // Ganti jika berbeda
$db_pass = "";     // Ganti jika berbeda
$db_name = "picker_db"; // Ganti jika berbeda
// -----------------------------

$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    echo json_encode(['error' => 'Koneksi Gagal: ' . $conn->connect_error]);
    exit();
}

// 1. Ambil dan validasi input (receipt_number)
$receipt_number = $_GET['receipt_number'] ?? '';
if (empty($receipt_number)) {
    echo json_encode(['error' => 'Nomor Resi diperlukan.']);
    $conn->close();
    exit();
}

// 2. Siapkan response utama
$response = [];

// 3. Ambil data utama dari picklists_b2b (termasuk nama picker & checker)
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
$response['receipt_number'] = $receipt_number;
$stmt_task->close();

// (Opsional: Ambil nama Packer jika diperlukan di halaman checker detail)
// ... (Kode query nama packer seperti di get_b2b_detail.php jika perlu) ...
$response['packer_name'] = null; // Default jika tidak diambil


// 4. Ambil semua item dari items_b2b
$items = [];
$items_sql = "SELECT * FROM items_b2b WHERE receipt_number = ?"; // Ambil semua kolom
$items_stmt = $conn->prepare($items_sql);
$items_stmt->bind_param("s", $receipt_number);
$items_stmt->execute();
$items_result = $items_stmt->get_result();

if ($items_result && $items_result->num_rows > 0) {

    // Siapkan statement untuk mengambil detail packing MENTAH per SKU
    $packing_sql = "SELECT no_packing, qty_packed
                    FROM packing_details
                    WHERE receipt_number = ? AND sku = ?";
    $packing_stmt = $conn->prepare($packing_sql);

    while($item_row = $items_result->fetch_assoc()) {
        $current_sku = $item_row['sku'];

        // Ambil SEMUA baris mentah dari packing_details untuk SKU ini
        $packing_stmt->bind_param("ss", $receipt_number, $current_sku);
        $packing_stmt->execute();
        $packing_result_raw = $packing_stmt->get_result();

        $scanned_packing_details = [];
        if ($packing_result_raw && $packing_result_raw->num_rows > 0) {
            while ($packing_raw_row = $packing_result_raw->fetch_assoc()) {
                $scanned_packing_details[] = [
                    'packing_number' => $packing_raw_row['no_packing'],
                    'packed_qty' => (int)$packing_raw_row['qty_packed'] // Pastikan integer
                ];
            }
        }
        // Masukkan data packing MENTAH ke dalam item
        $item_row['scanned_packing_details'] = $scanned_packing_details;

        // (Opsional) Logika bundle jika ada
        $item_row['is_bundle'] = false; // Asumsi B2B tidak punya bundle
        $item_row['components'] = [];

        $items[] = $item_row;
    }
    $packing_stmt->close(); // Tutup statement packing di luar loop while item
}
$items_stmt->close();
$response['items'] = $items;


// 5. Ambil data Packer (jika diperlukan oleh model PicklistTask.fromRawJson Anda)
//    Anda bisa copy-paste bagian ini dari get_b2b_detail.php jika model Anda memerlukannya
$response['packing_associations'] = [];
$response['unassigned_packing_numbers'] = [];
$response['all_packing_numbers'] = [];
// ... (Kode query packing_associations, unassigned, all_packing_numbers jika perlu) ...


// 6. Kirim data JSON dan tutup koneksi
echo json_encode($response);
$conn->close();
?>