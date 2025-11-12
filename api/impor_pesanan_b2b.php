<?php
// Set batas waktu eksekusi skrip menjadi tak terbatas (0 detik)
set_time_limit(0); 

// =================================================================
// PENCEGAHAN OUTPUT KOTOR: Baris-baris ini harus menjadi yang PERTAMA
// =================================================================
ob_start();
ini_set('display_errors', 1); 
error_reporting(E_ALL); 
ini_set('html_errors', 0); 

// Memuat semua library dari Composer
require 'vendor/autoload.php';
use PhpOffice\PhpSpreadsheet\IOFactory;

// Header, Konfigurasi, Koneksi DB
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");

$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) { 
    ob_clean(); 
    die(json_encode(['status' => 'error', 'message' => 'Koneksi DB gagal: ' . $conn->connect_error])); 
}

try {
    if (isset($_FILES['file'])) {
        $division = 'b2b'; 
        $picklists_table = "picklists_" . $division;
        $items_table = "items_" . $division;
        $bundles_table = "product_bundles_" . $division; 

        $file = $_FILES['file']['tmp_name'];
        $spreadsheet = IOFactory::load($file);
        $sheet = $spreadsheet->getActiveSheet();
        $highestRow = $sheet->getHighestRow();
        
        $conn->begin_transaction();
        $count = 0;

        for ($row = 2; $row <= $highestRow; $row++) {
            // Data Excel
            $idPick = (string)$sheet->getCell('A' . $row)->getValue();
            $noResi = (string)$sheet->getCell('B' . $row)->getValue();
            $sku = (string)$sheet->getCell('C' . $row)->getValue();
            $deskripsi = (string)$sheet->getCell('D' . $row)->getValue();
            $variasi = (string)$sheet->getCell('E' . $row)->getValue();
            $qty = (int)round((float)$sheet->getCell('F' . $row)->getCalculatedValue());
            $lokasi = (string)$sheet->getCell('G' . $row)->getValue();

            // DEBUGGING: Cek data yang dibaca dari Excel
            error_log("Row $row | Resi: $noResi | SKU: $sku | Qty: $qty");

            // VALIDASI: Hanya memproses jika data kunci terisi
            if (!empty($noResi) && !empty($sku) && $qty > 0) {
                
                // 1. Picklists
                $stmt1 = $conn->prepare("INSERT INTO $picklists_table (receipt_number, pick_id, status) VALUES (?, ?, 'baru') ON DUPLICATE KEY UPDATE pick_id=VALUES(pick_id)");
                if ($stmt1 === false) { throw new Exception("Prepare gagal (picklist $picklists_table): " . $conn->error); }
                $stmt1->bind_param("ss", $noResi, $idPick);
                $stmt1->execute();
                $stmt1->close();

                // 2. Cek Bundle: Apakah SKU Pesanan ($sku) adalah PARENT SKU?
                // Kita hanya perlu tahu apakah ada KOMPONEN yang terkait dengan SKU ini.
                $stmt_bundle_check = $conn->prepare("SELECT 1 FROM `$bundles_table` WHERE `parent_sku` = ? LIMIT 1");
                if ($stmt_bundle_check === false) { throw new Exception("Prepare gagal (bundle check $bundles_table): " . $conn->error); }
                $stmt_bundle_check->bind_param("s", $sku);
                $stmt_bundle_check->execute();
                $result_bundle = $stmt_bundle_check->get_result();
                $stmt_bundle_check->close();

                // Variabel untuk menyimpan Parent SKU di tabel items_mp
                $parent_sku_to_insert = NULL;

                if ($result_bundle->num_rows > 0) {
                    // KASUS BUNDLE: SKU pesanan adalah Parent SKU, maka isi kolom parent_sku dengan SKU itu sendiri
                    $parent_sku_to_insert = $sku;
                    $insert_sql = "INSERT INTO `$items_table` (`receipt_number`, `sku`, `description`, `variation`, `location`, `qty`, `parent_sku`) VALUES (?, ?, ?, ?, ?, ?, ?)";
                    $bind_types = "sssssis"; // Tambahan 's' untuk parent_sku
                } else {
                    // KASUS SKU BIASA: SKU tunggal, kolom parent_sku tetap NULL
                    $insert_sql = "INSERT INTO `$items_table` (`receipt_number`, `sku`, `description`, `variation`, `location`, `qty`) VALUES (?, ?, ?, ?, ?, ?)";
                    $bind_types = "sssssi";
                }

                // 3. INSERT data ke items_mp (Hanya 1x insert per baris Excel)
                $stmt_item = $conn->prepare($insert_sql);
                if ($stmt_item === false) { throw new Exception("Prepare gagal (item $items_table): " . $conn->error); }
                
                if ($result_bundle->num_rows > 0) {
                    // Bind untuk KASUS BUNDLE (7 parameter)
                    $stmt_item->bind_param($bind_types, $noResi, $sku, $deskripsi, $variasi, $lokasi, $qty, $parent_sku_to_insert);
                } else {
                    // Bind untuk KASUS SKU BIASA (6 parameter)
                    $stmt_item->bind_param($bind_types, $noResi, $sku, $deskripsi, $variasi, $lokasi, $qty);
                }

                $stmt_item->execute();
                $stmt_item->close();
                $count++;
            } else {
                // DEBUGGING: Baris Gagal Validasi
                error_log("Row $row GAGAL VALIDASI. Resi Kosong: " . empty($noResi) . ", SKU Kosong: " . empty($sku) . ", Qty <= 0: " . ($qty <= 0));
            }
        } 

        // Commit transaksi jika semua berhasil
        $conn->commit();
        $response = json_encode(['status' => 'success', 'message' => "Berhasil mengimpor $count baris data!"]);

    } else {
        $response = json_encode(['status' => 'error', 'message' => 'Tidak ada file yang diunggah.']);
    }
} catch (Exception $e) {
    $conn->rollback();
    $response = json_encode(['status' => 'error', 'message' => 'Terjadi error saat impor: ' . $e->getMessage()]);
}

$conn->close();

// FINAL OUTPUT
ob_clean(); 
echo $response;
?>