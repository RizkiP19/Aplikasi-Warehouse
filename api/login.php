<?php
// Izinkan akses dari semua origin (untuk development)
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST, GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");
header("Content-Type: application/json");

// Memaksa PHP untuk menampilkan error (berguna saat debugging)
ini_set('display_errors', 1);
error_reporting(E_ALL);

// --- Koneksi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
// -----------------------

$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    die(json_encode(['status' => 'error', 'message' => 'Koneksi database gagal.']));
}

$account_id = $_POST['account_id'] ?? '';

if (empty($account_id)) {
    echo json_encode(['status' => 'error', 'message' => 'Account ID harus diisi']);
    exit();
}

// Cek apakah akun ada dan sudah disetujui
$stmt = $conn->prepare("SELECT name, email, role, division FROM users WHERE account_id = ? AND status = 'approved'");
$stmt->bind_param("s", $account_id);
$stmt->execute();
$result = $stmt->get_result();

if ($result->num_rows > 0) {
    $user_data = $result->fetch_assoc();
    echo json_encode(['status' => 'success', 'message' => 'Login berhasil!', 'data' => $user_data]);
} else {
    // Jika tidak ditemukan, cek apakah akunnya ada tapi masih 'pending'
    $check_pending_stmt = $conn->prepare("SELECT account_id FROM users WHERE account_id = ? AND status = 'pending'");
    $check_pending_stmt->bind_param("s", $account_id);
    $check_pending_stmt->execute();
    if ($check_pending_stmt->get_result()->num_rows > 0) {
        echo json_encode(['status' => 'error', 'message' => 'Login gagal: Akun Anda masih menunggu persetujuan admin.']);
    } else {
        echo json_encode(['status' => 'error', 'message' => 'Account ID tidak ditemukan atau belum disetujui.']);
    }
    $check_pending_stmt->close();
}

$stmt->close();
$conn->close();
?>