<?php
// Memuat semua library dari Composer
require 'vendor/autoload.php';

use PHPMailer\PHPMailer\PHPMailer;

// --- Konfigurasi ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
// --------------------

$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) {
    die("Koneksi database gagal.");
}

$token = $_GET['token'] ?? '';

if (empty($token)) {
    die("<h1>Error</h1><p>Token penolakan tidak valid atau kosong.</p>");
}

// Cari pendaftaran berdasarkan token di tabel SEMENTARA
$stmt = $conn->prepare("SELECT * FROM pending_registrations WHERE approval_token = ?");
$stmt->bind_param("s", $token);
$stmt->execute();
$result = $stmt->get_result();

if ($result->num_rows > 0) {
    $user_pending = $result->fetch_assoc();
    
    // HAPUS data pendaftaran dari tabel sementara
    $delete_stmt = $conn->prepare("DELETE FROM pending_registrations WHERE approval_token = ?");
    $delete_stmt->bind_param("s", $token);
    
    if ($delete_stmt->execute()) {
        // (Opsional) Kirim email notifikasi penolakan ke PENGGUNA
        $mail = new PHPMailer(true);
        try {
            // Konfigurasi SMTP Anda (sama seperti di register.php)
            $mail->isSMTP();
            $mail->Host       = 'smtp.gmail.com';
            $mail->SMTPAuth   = true;
            $mail->Username   = 'awarehouse09@gmail.com';
            $mail->Password   = 'zqsv hbje rvcn nbiq';
            $mail->SMTPSecure = PHPMailer::ENCRYPTION_SMTPS;
            $mail->Port       = 465;

            $mail->setFrom('no-reply@awarehouse.com', 'Awarehouse');
            $mail->addAddress($user_pending['email'], $user_pending['name']);
            $mail->isHTML(true);
            $mail->Subject = 'Pendaftaran Akun Ditolak';
            $mail->Body    = "<h1>Pendaftaran Ditolak</h1>
                              <ul>
                              <li><b>Nama:</b> {$user_pending['name']}</li>
                              <li><b>Email:</b> {$user_pending['email']}</li>
                              <li><b>Peran:</b> {$user_pending['role']}</li>
                              <li><b>Divisi:</b> {$user_pending['division']}</li>
                              </ul>
                              <p>Halo {$user_pending['name']}, mohon maaf pendaftaran Anda untuk aplikasi Picker App tidak dapat disetujui saat ini.</p>
                              <p>Silakan hubungi administrator untuk informasi lebih lanjut.</p>";
            $mail->send();
            echo "<h1>Penolakan Berhasil!</h1><p>Pendaftaran untuk {$user_pending['email']} telah dibatalkan dan email notifikasi telah dikirim.</p>";

        } catch (Exception $e) {
            echo "Pendaftaran berhasil ditolak, tetapi email notifikasi gagal dikirim: {$mail->ErrorInfo}";
        }
    }
} else {
    echo "<h1>Token Tidak Valid</h1><p>Token ini tidak valid atau pendaftaran sudah diproses sebelumnya.</p>";
}

$stmt->close();
$conn->close();
?>