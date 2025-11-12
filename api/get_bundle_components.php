<?php
// Mengatur header agar output berupa JSON dan mengizinkan akses dari mana saja (CORS)
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');

// --- 1. Konfigurasi Koneksi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";

// Membuat koneksi ke database
$conn = new mysqli($servername, $username, $password, $dbname);

// Cek koneksi, jika gagal, kirim pesan error dalam format JSON
if ($conn->connect_error) {
    echo json_encode(['error' => 'Koneksi database gagal: ' . $conn->connect_error]);
    die();
}

// --- 2. Ambil Parameter dari URL ---
// Cek apakah parameter parent_sku ada di URL
if (!isset($_GET['parent_sku'])) {
    echo json_encode(['error' => 'Parameter parent_sku tidak ditemukan.']);
    die();
}

$parent_sku = $_GET['parent_sku'];

// --- 3. Siapkan dan Eksekusi Query dengan Prepared Statement (Aman dari SQL Injection) ---
$sql = "SELECT component_sku, bundle_description, quantity_in_bundle 
        FROM product_bundles_mp 
        WHERE parent_sku = ?";

// Menyiapkan statement
$stmt = $conn->prepare($sql);

// Mengikat parameter ke statement
$stmt->bind_param("s", $parent_sku);

// Mengeksekusi statement
$stmt->execute();

// Mendapatkan hasil
$result = $stmt->get_result();

// --- 4. Proses Hasil dan Buat Array ---
$components = [];
if ($result->num_rows > 0) {
    // Looping melalui setiap baris hasil query
    while ($row = $result->fetch_assoc()) {
        // Menambahkan data ke array $components dengan format key yang benar
        $components[] = [
            'component_sku'   => $row['component_sku'],
            'description'     => $row['bundle_description'],
            'variation'       => '', // Kosongkan jika tidak ada di tabel, atau join dengan tabel produk
            'qty_in_bundle'   => $row['quantity_in_bundle'] // Ini adalah bagian PENTING yang menyesuaikan nama kolom
        ];
    }
}

// --- 5. Tampilkan Hasil sebagai JSON ---
echo json_encode($components);

// --- 6. Tutup Koneksi ---
$stmt->close();
$conn->close();

?>