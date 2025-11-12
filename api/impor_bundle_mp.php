<?php
// Header, Konfigurasi, Koneksi DB
require 'vendor/autoload.php';
use PhpOffice\PhpSpreadsheet\IOFactory;
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
ini_set('display_errors', 1); error_reporting(E_ALL);

$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) { die(json_encode(['status' => 'error', 'message' => 'Koneksi DB gagal.'])); }

try {
    if (isset($_FILES['file'])) {
        $division = 'mp'; // Divisi sudah ditentukan
        $bundles_table = "product_bundles_" . $division;

        $file = $_FILES['file']['tmp_name'];
        $spreadsheet = IOFactory::load($file);
        $sheet = $spreadsheet->getActiveSheet();
        $highestRow = $sheet->getHighestRow();
        $count = 0;

        $conn->begin_transaction();
        
        // Mengumpulkan semua parent_sku unik untuk menghapus definisi lama
        $unique_parents = [];
        for ($row = 2; $row <= $highestRow; $row++) {
            $parent_sku = (string)$sheet->getCell('A'.$row)->getValue();
            if(!empty($parent_sku) && !in_array($parent_sku, $unique_parents)) {
                $unique_parents[] = $parent_sku;
            }
        }

        if(!empty($unique_parents)) {
            $placeholders = implode(',', array_fill(0, count($unique_parents), '?'));
            $stmt_delete = $conn->prepare("DELETE FROM $bundles_table WHERE parent_sku IN ($placeholders)");
            
            // --- PENGECEKAN ERROR DITAMBAHKAN ---
            if ($stmt_delete === false) {
                throw new Exception("Prepare statement gagal (DELETE): " . $conn->error);
            }

            $stmt_delete->bind_param(str_repeat('s', count($unique_parents)), ...$unique_parents);
            $stmt_delete->execute();
            $stmt_delete->close();
        }

        // Looping untuk memasukkan data baru
        for ($row = 2; $row <= $highestRow; $row++) {
            $parent_sku = (string)$sheet->getCell('A'.$row)->getValue();
            $desc = (string)$sheet->getCell('B'.$row)->getValue();
            $comp_sku = (string)$sheet->getCell('C'.$row)->getValue();
            $qty = (int)$sheet->getCell('D'.$row)->getValue();

            if (!empty($parent_sku) && !empty($comp_sku) && is_numeric($qty)) {
                $stmt = $conn->prepare("INSERT INTO $bundles_table (parent_sku, bundle_description, component_sku, quantity_in_bundle) VALUES (?, ?, ?, ?)");
                
                // --- PENGECEKAN ERROR DITAMBAHKAN ---
                if ($stmt === false) {
                    throw new Exception("Prepare statement gagal (INSERT): " . $conn->error);
                }

                $stmt->bind_param("sssi", $parent_sku, $desc, $comp_sku, $qty);
                $stmt->execute();
                $stmt->close();
                $count++;
            }
        }

        $conn->commit();
        echo json_encode(['status' => 'success', 'message' => "Berhasil mengimpor $count komponen definisi bundle!"]);
    } else {
        throw new Exception('Tidak ada file yang diunggah.');
    }
} catch (Exception $e) {
    if($conn->ping()) $conn->rollback();
    echo json_encode(['status' => 'error', 'message' => 'Error: ' . $e->getMessage()]);
}
$conn->close();
?>