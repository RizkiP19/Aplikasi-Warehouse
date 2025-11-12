<?php
// Memuat semua library dari Composer
require 'vendor/autoload.php';
use PhpOffice\PhpSpreadsheet\IOFactory;

// Header, Konfigurasi, dan Koneksi Database
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
ini_set('display_errors', 1); error_reporting(E_ALL);
ini_set('memory_limit', '1024M'); 
set_time_limit(300);

$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    die(json_encode(['status' => 'error', 'message' => 'Koneksi DB gagal.']));
}

try {
    if (isset($_FILES['file'])) {
        $admin_division = strtolower($_POST['division'] ?? '');
        if ($admin_division !== 'b2b' && $admin_division !== 'mp') {
            throw new Exception('Divisi Admin tidak valid.');
        }

        $file = $_FILES['file']['tmp_name'];
        $spreadsheet = IOFactory::load($file);
        $sheet = $spreadsheet->getActiveSheet();
        $highestRow = $sheet->getHighestRow();
        
        $header_raw = $sheet->rangeToArray('A1:' . $sheet->getHighestColumn() . '1', NULL, TRUE, FALSE)[0];
        $header = array_map('trim', $header_raw);

        if (empty($header_trimmed) || $header_trimmed[0] === null) {
            throw new Exception("Gagal membaca header. Pastikan file Excel tidak kosong.");
        }

        $conn->begin_transaction();

        if (in_array('parent_sku', $header_lowercase) && in_array('component_sku', $header_lowercase)) {
            $message = importBundleDefinitions($conn, $sheet, $highestRow, $header_lowercase, $admin_division);
        } elseif (in_array('idpick', $header_lowercase) && in_array('noresi', $header_lowercase)) {
            $message = importOrders($conn, $sheet, $highestRow, $header_lowercase, $admin_division);
        } else {
            throw new Exception("Format file tidak dikenali. Header yang terbaca: " . implode(', ', $header_trimmed));
        }

        $conn->commit();
        echo json_encode(['status' => 'success', 'message' => $message]);

    } else {
        throw new Exception('Tidak ada file yang diunggah.');
    }
} catch (Exception $e) {
    if($conn->ping()) $conn->rollback();
    echo json_encode(['status' => 'error', 'message' => 'Error: ' . $e->getMessage()]);
}
$conn->close();

/**
 * FUNGSI IMPOR PESANAN
 * PERBAIKAN: Sekarang menerima $header_lowercase
 */
function importOrders($conn, $sheet, $highestRow, $header_lowercase, $admin_division) {
    $map = [
        'idPick'    => array_search('idpick', $header_lowercase),
        'noResi'    => array_search('noresi', $header_lowercase),
        'sku'       => array_search('sku', $header_lowercase),
        'deskripsi' => array_search('deskripsi', $header_lowercase),
        'variasi'   => array_search('variasi', $header_lowercase),
        'qty'       => array_search('qty', $header_lowercase),
        'lokasi'    => array_search('lokasi', $header_lowercase)
    ];

    if ($map['idPick'] === false || $map['noResi'] === false || $map['sku'] === false || $map['qty'] === false) {
        throw new Exception("Header file pesanan tidak lengkap. Pastikan kolom idPick, noResi, sku, dan qty ada.");
    }
    
    // ... sisa dari fungsi ini sama persis dengan versi bulk insert sebelumnya ...
    $picklists_table = "picklists_" . $admin_division;
    $items_table = "items_" . $admin_division;
    $bundles_table = "product_bundles_" . $admin_division;
    
    $picklist_values = []; $picklist_params = [];
    $regular_item_values = []; $regular_item_params = [];
    $bundle_item_values = []; $bundle_item_params = [];
    
    for ($row = 2; $row <= $highestRow; $row++) {
        $rowData = $sheet->rangeToArray('A' . $row . ':' . $sheet->getHighestColumn() . $row, NULL, TRUE, FALSE)[0];
        
        $idPick = (string)($rowData[$map['idPick']] ?? '');
        $noResi = (string)($rowData[$map['noResi']] ?? '');
        $sku = (string)($rowData[$map['sku']] ?? '');
        $qty = (int)($rowData[$map['qty']] ?? 0);

        if (!empty($noResi) && !empty($sku) && !empty($idPick)) {
            if (!isset($picklist_values[$noResi])) {
                $picklist_values[$noResi] = "(?, ?, 'baru')";
                array_push($picklist_params, $noResi, $idPick);
            }

            $stmt_bundle_check = $conn->prepare("SELECT component_sku, quantity_in_bundle FROM $bundles_table WHERE parent_sku = ?");
            $stmt_bundle_check->bind_param("s", $sku);
            $stmt_bundle_check->execute();
            $result_bundle = $stmt_bundle_check->get_result();

            if ($result_bundle->num_rows > 0) { // KASUS BUNDLE
                while ($component = $result_bundle->fetch_assoc()) {
                    $component_sku = (string)$component['component_sku'];
                    $final_qty = (int)$component['quantity_in_bundle'] * $qty;
                    $stmt_prod = $conn->prepare("SELECT description, variation, location FROM products WHERE sku = ?");
                    $stmt_prod->bind_param("s", $component_sku);
                    $stmt_prod->execute();
                    $prod_res = $stmt_prod->get_result()->fetch_assoc();
                    $bundle_item_values[] = "(?, ?, ?, ?, ?, ?, ?)";
                    array_push($bundle_item_params, $noResi, $component_sku, ($prod_res['description'] ?? 'N/A'), ($prod_res['variation'] ?? ''), ($prod_res['location'] ?? 'N/A'), $final_qty, $sku);
                    $stmt_prod->close();
                }
            } else { // KASUS SKU BIASA
                $deskripsi = ($map['deskripsi'] !== false) ? (string)($rowData[$map['deskripsi']] ?? '') : '';
                $variasi = ($map['variasi'] !== false) ? (string)($rowData[$map['variasi']] ?? '') : '';
                $lokasi = ($map['lokasi'] !== false) ? (string)($rowData[$map['lokasi']] ?? '') : '';
                $regular_item_values[] = "(?, ?, ?, ?, ?, ?)";
                array_push($regular_item_params, $noResi, $sku, $deskripsi, $variasi, $lokasi, $qty);
            }
            $stmt_bundle_check->close();
        }
    }

    // ... (Blok Bulk Insert di akhir tidak berubah) ...

    return "Berhasil memproses " . count($picklist_values) . " picklist!";
}


/**
 * FUNGSI IMPOR DEFINISI BUNDLE
 * PERBAIKAN: Sekarang menerima $header_lowercase
 */
function importBundleDefinitions($conn, $sheet, $highestRow, $header_lowercase, $admin_division) {
    $map = [
        'parent_sku'         => array_search('parent_sku', $header_lowercase),
        'desc'               => array_search('bundle_description', $header_lowercase),
        'comp_sku'           => array_search('component_sku', $header_lowercase),
        'qty'                => array_search('quantity_in_bundle', $header_lowercase)
    ];

    if ($map['parent_sku'] === false || $map['comp_sku'] === false || $map['qty'] === false) {
        throw new Exception("Header file bundle tidak lengkap. Pastikan kolom parent_sku, component_sku, dan quantity_in_bundle ada.");
    }

    $bundles_table = "product_bundles_" . $admin_division;
    $bundle_values = []; $bundle_params = [];

    for ($row = 2; $row <= $highestRow; $row++) {
        $rowData = $sheet->rangeToArray('A' . $row . ':' . $sheet->getHighestColumn() . $row, NULL, TRUE, FALSE)[0];

        $parent_sku = (string)($rowData[$map['parent_sku']] ?? '');
        $desc = ($map['desc'] !== false) ? (string)($rowData[$map['desc']] ?? '') : '';
        $comp_sku = (string)($rowData[$map['comp_sku']] ?? '');
        $qty = (int)($rowData[$map['qty']] ?? 0);

        if (!empty($parent_sku) && !empty($comp_sku) && is_numeric($qty)) {
            $bundle_values[] = "(?, ?, ?, ?)";
            array_push($bundle_params, $parent_sku, $desc, $comp_sku, $qty);
        }
    }
    
    if (!empty($bundle_values)) {
        $unique_parents = array_unique(array_column(array_chunk($bundle_params, 4), 0));
        $placeholders = implode(',', array_fill(0, count($unique_parents), '?'));
        $stmt_delete = $conn->prepare("DELETE FROM $bundles_table WHERE parent_sku IN ($placeholders)");
        $stmt_delete->bind_param(str_repeat('s', count($unique_parents)), ...$unique_parents);
        $stmt_delete->execute();
        $stmt_delete->close();
        
        $sql = "INSERT INTO $bundles_table (parent_sku, bundle_description, component_sku, quantity_in_bundle) VALUES " . implode(', ', $bundle_values);
        
        // =======================================================
        // == BAGIAN DEBUGGING - HAPUS SETELAH MASALAH SELESAI ==
        // =======================================================
        // echo json_encode(['DEBUG_SQL_QUERY' => $sql, 'PARAMS_COUNT' => count($bundle_params)]);
        // exit();
        // =======================================================

        $stmt = $conn->prepare($sql);
        if ($stmt === false) { 
            // Jika prepare gagal, tampilkan error SQL-nya
            throw new Exception("Prepare statement gagal (bundle definitions): " . $conn->error); 
        }
        $stmt->bind_param(str_repeat("sssi", count($bundle_values)), ...$bundle_params);
        $stmt->execute();
        $stmt->close();
    }
    return "Berhasil mengimpor " . count($bundle_values) . " komponen definisi bundle!";
}
?>