<?php
// Memuat library PhpSpreadsheet dari folder vendor
require 'vendor/autoload.php';

use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
// -----------------------------

$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    die("Koneksi Gagal: " . $conn->connect_error);
}

// --- Ambil Parameter Filter dari URL ---
$receipt_number = $_GET['receiptNumber'] ?? '';
$start_date = $_GET['startDate'] ?? '';
$end_date = $_GET['endDate'] ?? '';

// --- Query Utama (Hapus SUM(no_ctn)) ---
$sql = "SELECT 
            pd.receipt_number,
            pd.no_packing,
            pd.sku,
            SUM(pd.qty_packed) as total_qty_packed, -- Menjumlahkan QTY (Ini Benar)
            pd.no_ctn,                            -- Ambil no_ctn per baris
            i.description,
            i.variation
        FROM packing_details pd
        LEFT JOIN items_b2b i ON pd.receipt_number = i.receipt_number AND pd.sku = i.sku
        WHERE 1=1";

$params = [];
$types = "";

// --- Filter (Tidak Berubah) ---
if (!empty($receipt_number)) {
    $sql .= " AND pd.receipt_number LIKE ?";
    $params[] = "%" . $receipt_number . "%";
    $types .= "s";
}
if (!empty($start_date) && !empty($end_date)) {
    $sql .= " AND DATE(pd.created_at) BETWEEN ? AND ?";
    $params[] = $start_date;
    $params[] = $end_date;
    $types .= "ss";
}

// --- Group By (Tidak Berubah) ---
$sql .= " GROUP BY pd.receipt_number, pd.no_packing, pd.sku, pd.no_ctn, i.description, i.variation";
$sql .= " ORDER BY pd.receipt_number, pd.no_packing, pd.sku";
// --- Akhir Query Utama ---


$stmt = $conn->prepare($sql);
if ($stmt === false) {
     die("Prepare failed: (" . $conn->errno . ") " . $conn->error);
}
if ($types) {
    $stmt->bind_param($types, ...$params);
}
$stmt->execute();
$result = $stmt->get_result();

// --- Buat File Excel ---
$spreadsheet = new Spreadsheet();
$sheet = $spreadsheet->getActiveSheet();
$sheet->setTitle('Laporan B2B');

$current_receipt = null;
$row_num = 1;
$total_ctn_for_receipt = 0; // Variabel untuk menyimpan total CTN

if ($result->num_rows > 0) {
    while($row = $result->fetch_assoc()) {
        // --- Jika No Pesanan berubah ---
        if ($row['receipt_number'] !== $current_receipt) {
            if ($current_receipt !== null) { $row_num++; } // Beri spasi antar pesanan
            $current_receipt = $row['receipt_number'];

            // === PERUBAHAN UTAMA: Query untuk menghitung total CTN ===
            $sql_ctn_count = "SELECT COUNT(DISTINCT no_ctn) AS total_ctn_count 
                              FROM packing_details 
                              WHERE receipt_number = ? 
                              AND no_ctn IS NOT NULL 
                              AND no_ctn != ''";
            $stmt_ctn = $conn->prepare($sql_ctn_count);
            if ($stmt_ctn) {
                $stmt_ctn->bind_param("s", $current_receipt);
                $stmt_ctn->execute();
                $result_ctn = $stmt_ctn->get_result();
                if ($ctn_count_row = $result_ctn->fetch_assoc()) {
                    $total_ctn_for_receipt = (int)$ctn_count_row['total_ctn_count'];
                } else {
                    $total_ctn_for_receipt = 0; // Default jika query gagal/kosong
                }
                $stmt_ctn->close();
            } else {
                 $total_ctn_for_receipt = 0; // Default jika prepare gagal
            }
            // === AKHIR PERUBAHAN UTAMA ===

            // --- Tulis Header untuk No Pesanan Baru ---
            $sheet->setCellValue('A' . $row_num, 'No Pesanan :');
            $sheet->setCellValue('B' . $row_num, $current_receipt); // Letakkan nomor resi di kolom B
            $row_num++;
            $sheet->setCellValue('A' . $row_num, 'Total CTN :');
            $sheet->setCellValue('B' . $row_num, $total_ctn_for_receipt); // Tulis total CTN di kolom B
            $row_num++; // Spasi
            $row_num++;
            $row_num++;
            // Header Tabel Detail
            $sheet->setCellValue('A' . $row_num, 'SKU');
            $sheet->setCellValue('B' . $row_num, 'Deskripsi');
            $sheet->setCellValue('C' . $row_num, 'Variasi');
            $sheet->setCellValue('D' . $row_num, 'QTY');
            $sheet->setCellValue('E' . $row_num, 'No. Packing');
            $sheet->setCellValue('F' . $row_num, 'No. CTN');
            // Style Header (Opsional)
            $headerStyle = [
                'font' => ['bold' => true],
                'alignment' => ['horizontal' => \PhpOffice\PhpSpreadsheet\Style\Alignment::HORIZONTAL_CENTER],
            ];
            $sheet->getStyle('A'.$row_num.':F'.$row_num)->applyFromArray($headerStyle);
            $row_num++;
        }

        // --- Isi baris data detail (Tidak Berubah) ---
        $sheet->setCellValue('A' . $row_num, $row['sku']);
        $sheet->setCellValue('B' . $row_num, $row['description']);
        $sheet->setCellValue('C' . $row_num, $row['variation']);
        $sheet->setCellValue('D' . $row_num, $row['total_qty_packed']); // Menggunakan hasil SUM() QTY
        $sheet->setCellValue('E' . $row_num, $row['no_packing']);
        $sheet->setCellValue('F' . $row_num, $row['no_ctn'] ?? 'Belum di-pack'); // no_ctn dari query utama
        $row_num++;
    }

    // --- (Opsional) Auto-size kolom setelah loop selesai ---
    foreach (range('A', 'F') as $col) {
        $sheet->getColumnDimension($col)->setAutoSize(true);
    }

} else {
    $sheet->setCellValue('A1', 'Tidak ada data yang ditemukan untuk filter yang dipilih.');
}

// --- Kirim File ke Browser untuk di-download (tidak berubah) ---
$filename = "Laporan_Packing_B2B_" . date('Y-m-d') . ".xlsx";
header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
header('Content-Disposition: attachment;filename="' . $filename . '"');
header('Cache-Control: max-age=0');

$writer = new Xlsx($spreadsheet);
$writer->save('php://output');

$stmt->close();
$conn->close();
exit();
?>