<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *'); // Sesuaikan untuk produksi
header('Access-Control-Allow-Methods: POST, OPTIONS'); // Izinkan OPTIONS untuk preflight
header('Access-Control-Allow-Headers: Content-Type');

// Handle preflight request (OPTIONS)
if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    http_response_code(200);
    exit();
}

// Tampilkan error untuk debugging
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root"; // GANTI JIKA BERBEDA DI HOSTING ANDA
$db_pass = "";     // GANTI JIKA BERBEDA DI HOSTING ANDA
$db_name = "picker_db"; // GANTI JIKA BERBEDA DI HOSTING ANDA

// --- PERBAIKAN: Gunakan variabel konfigurasi yang benar ---
$conn = new mysqli($host, $db_user, $db_pass, $db_name);

// Cek koneksi
if ($conn->connect_error) {
    // Kirim response JSON error dan hentikan script
    echo json_encode(['status' => 'error', 'message' => 'Koneksi database gagal: ' . $conn->connect_error]);
    exit();
}

// --- Ambil Data dari Flutter App ---
$receipt_number = $_POST['receipt_number'] ?? '';
$no_ctn = $_POST['no_ctn'] ?? '';
$no_packing = $_POST['no_packing'] ?? '';
$packer_id = $_POST['user_id'] ?? ''; // Pastikan Flutter mengirim 'user_id'

// Validasi dasar input
if (empty($receipt_number) || empty($no_ctn) || empty($no_packing) || empty($packer_id)) {
    echo json_encode(['status' => 'error', 'message' => 'Data tidak lengkap (No. Resi, No. CTN, No. Packing, User ID wajib diisi).']);
    $conn->close();
    exit();
}

// --- Logika UPDATE ---
// Siapkan perintah SQL UPDATE. Pastikan nama kolom `packer_id` benar.
$sql = "UPDATE packing_details SET no_ctn = ?, packer_id = ? WHERE receipt_number = ? AND no_packing = ?";
$stmt = $conn->prepare($sql);

// Periksa apakah prepare statement berhasil
if ($stmt === false) {
     echo json_encode(['status' => 'error', 'message' => 'Gagal menyiapkan statement SQL: ' . $conn->error]);
     $conn->close();
     exit();
}

// Bind parameter ke statement
$stmt->bind_param("ssss", $no_ctn, $packer_id, $receipt_number, $no_packing);

// Eksekusi statement
if ($stmt->execute()) {
    // Periksa apakah ada baris yang terpengaruh (berhasil diupdate)
    if ($stmt->affected_rows > 0) {
        echo json_encode(['status' => 'success', 'message' => 'Asosiasi CTN berhasil disimpan.']);
    } else {
        // Tidak ada baris yang terupdate, mungkin karena No. Packing tidak cocok
        echo json_encode(['status' => 'warning', 'message' => 'Data terkirim, tapi No. Packing tidak ditemukan atau data CTN/Packer ID sama dengan sebelumnya.']);
    }
} else {
    // Tampilkan pesan error jika eksekusi gagal
    echo json_encode(['status' => 'error', 'message' => 'Gagal memperbarui data di database: ' . $stmt->error]);
}

// Tutup statement dan koneksi
$stmt->close();
$conn->close();
?>