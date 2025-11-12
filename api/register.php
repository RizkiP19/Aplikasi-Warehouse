<?php
// Izinkan akses dari semua origin (untuk development)
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST, GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");
header("Content-Type: application/json");

// Memaksa PHP untuk menampilkan error (berguna saat debugging)
ini_set('display_errors', 1);
error_reporting(E_ALL);

// Memuat semua library dari Composer
require 'vendor/autoload.php';

use PHPMailer\PHPMailer\PHPMailer;

// --- Konfigurasi ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$main_admin_email = "awarehouse09@gmail.com"; // Email admin utama
$api_url = "http://10.128.5.252/api";    // Ganti dengan domain Anda

// --------------------

// Buat koneksi ke database
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    die(json_encode(['status' => 'error', 'message' => 'Koneksi database gagal.']));
}

// Ambil data dari request POST yang dikirim oleh Flutter
$name = $_POST['name'] ?? '';
$email = $_POST['email'] ?? '';
$role = $_POST['role'] ?? '';
$division = $_POST['division'] ?? '';

// Validasi input
if (empty($name) || empty($email) || empty($role) || empty($division)) {
    echo json_encode(['status' => 'error', 'message' => 'Semua kolom harus diisi']);
    exit();
}

// 1. Cek batas 5 akun per email
$email_check_stmt = $conn->prepare("SELECT COUNT(*) as count FROM users WHERE email = ?");
$email_check_stmt->bind_param("s", $email);
$email_check_stmt->execute();
$result = $email_check_stmt->get_result();
$row = $result->fetch_assoc();
if ($row['count'] >= 5) {
    echo json_encode(['status' => 'error', 'message' => 'Pendaftaran gagal: Email ini sudah mencapai batas 5 akun.']);
    exit();
}
$email_check_stmt->close();

// 2. Cek duplikasi kombinasi email, role, dan division
$combo_check_stmt = $conn->prepare("SELECT account_id FROM users WHERE email = ? AND role = ? AND division = ?");
$combo_check_stmt->bind_param("sss", $email, $role, $division);
$combo_check_stmt->execute();
if ($combo_check_stmt->get_result()->num_rows > 0) {
    echo json_encode(['status' => 'error', 'message' => 'Pendaftaran gagal: Kombinasi email, peran, dan divisi ini sudah ada.']);
    exit();
}
$combo_check_stmt->close();


// Buat Token Persetujuan yang unik dan aman
$approval_token = bin2hex(random_bytes(32));

// Simpan data ke tabel sementara 'pending_registrations'
$stmt = $conn->prepare("INSERT INTO pending_registrations (name, email, role, division, approval_token) VALUES (?, ?, ?, ?, ?)");
$stmt->bind_param("sssss", $name, $email, $role, $division, $approval_token);

if ($stmt->execute()) {
    // Jika berhasil disimpan, kirim email PERSETUJUAN ke ADMIN UTAMA
    $mail = new PHPMailer(true);
    try {
        // Konfigurasi SMTP dari hosting Anda (ganti sesuai detail dari cPanel)
        $mail->isSMTP();
        $mail->Host       = 'smtp.gmail.com'; // Ganti dengan SMTP host Anda
        $mail->SMTPAuth   = true;
        $mail->Username   = 'awarehouse09@gmail.com'; // Ganti dengan email hosting Anda
        $mail->Password   = 'zqsv hbje rvcn nbiq'; // Ganti dengan password email
        $mail->SMTPSecure = PHPMailer::ENCRYPTION_SMTPS;
        $mail->Port       = 465;

        $mail->setFrom('no-reply@awarehouse.com', 'Notifikasi Registrasi Awarehouse');
        $mail->addAddress($main_admin_email, 'Admin Utama');
        $mail->isHTML(true);
        $mail->Subject = 'Persetujuan Registrasi Akun Baru';
        
        // Buat link persetujuan dan penolakan
        $approval_link = "$api_url/approve_user.php?token=" . $approval_token;
        $rejection_link = "$api_url/reject_user.php?token=" . $approval_token;
        
        $mail->Body = "<h1>Permintaan Registrasi Baru</h1>
                      <p>Sebuah akun baru telah didaftarkan dengan detail berikut:</p>
                      <ul>
                        <li><b>Nama:</b> $name</li>
                        <li><b>Email:</b> $email</li>
                        <li><b>Peran:</b> $role</li>
                        <li><b>Divisi:</b> $division</li>
                      </ul>
                      <p>Silakan setujui atau tolak pendaftaran ini:</p>
                      <a href='$approval_link' style='padding: 10px 15px; background-color: #28a745; color: white; text-decoration: none; border-radius: 5px; margin-right: 10px;'>SETUJUI</a>
                      <a href='$rejection_link' style='padding: 10px 15px; background-color: #dc3545; color: white; text-decoration: none; border-radius: 5px;'>TOLAK</a>";

        $mail->send();
        echo json_encode(['status' => 'success', 'message' => 'Registrasi berhasil! Pendaftaran Anda sedang menunggu persetujuan dari admin.']);

    } catch (Exception $e) {
        echo json_encode(['status' => 'error', 'message' => "Registrasi tercatat, tapi notifikasi ke admin gagal: {$mail->ErrorInfo}"]);
    }
} else {
    echo json_encode(['status' => 'error', 'message' => 'Registrasi gagal.']);
}

$stmt->close();
$conn->close();
?>