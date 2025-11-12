<?php
// Memuat semua library dari Composer
require 'vendor/autoload.php';

use PHPMailer\PHPMailer\PHPMailer;
use Picqer\Barcode\BarcodeGeneratorPNG;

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
    die("<h1>Error</h1><p>Token persetujuan tidak valid atau kosong.</p>");
}

// Cari pendaftaran berdasarkan token di tabel SEMENTARA
$stmt = $conn->prepare("SELECT * FROM pending_registrations WHERE approval_token = ?");
$stmt->bind_param("s", $token);
$stmt->execute();
$result = $stmt->get_result();

if ($result->num_rows > 0) {
    $user_pending = $result->fetch_assoc();

    // Buat Account ID yang unik untuk dimasukkan ke tabel users
    do {
        $account_id = str_pad(random_int(0, 99999999), 8, '0', STR_PAD_LEFT);
        $check_id_stmt = $conn->prepare("SELECT account_id FROM users WHERE account_id = ?");
        $check_id_stmt->bind_param("s", $account_id);
        $check_id_stmt->execute();
    } while ($check_id_stmt->get_result()->num_rows > 0);
    $check_id_stmt->close();
    
    // PINDAHKAN DATA: Masukkan ke tabel 'users'
    $insert_stmt = $conn->prepare("INSERT INTO users (account_id, name, email, role, division) VALUES (?, ?, ?, ?, ?)");
    $insert_stmt->bind_param("sssss", $account_id, $user_pending['name'], $user_pending['email'], $user_pending['role'], $user_pending['division']);
    
    if ($insert_stmt->execute()) {
        // HAPUS data dari tabel sementara setelah berhasil dipindah
        $delete_stmt = $conn->prepare("DELETE FROM pending_registrations WHERE approval_token = ?");
        $delete_stmt->bind_param("s", $token);
        $delete_stmt->execute();

        // Kirim email KONFIRMASI ke PENGGUNA dengan Account ID baru
        $generator = new BarcodeGeneratorPNG();
        $barcode_image = $generator->getBarcode($account_id, $generator::TYPE_CODE_128, 2, 50);

        $mail = new PHPMailer(true);
        try {
            // Konfigurasi SMTP Anda (ganti sesuai detail cPanel)
            $mail->isSMTP();
            $mail->Host       = 'smtp.gmail.com';
            $mail->SMTPAuth   = true;
            $mail->Username   = 'awarehouse09@gmail.com';
            $mail->Password   = 'zqsv hbje rvcn nbiq';
            $mail->SMTPSecure = PHPMailer::ENCRYPTION_SMTPS;
            $mail->Port       = 465;

            $mail->setFrom('no-reply@awarehouse.com', 'Awarehouse');
            $mail->addAddress($user_pending['email'], $user_pending['name']);
            $mail->addStringEmbeddedImage($barcode_image, 'barcodeid', 'barcode.png', 'base64', 'image/png');
            $mail->isHTML(true);
            $mail->Subject = 'Akun Anda Telah Disetujui';
            $mail->Body    = "<h1>Akun Disetujui!</h1>
                              <ul>
                              <li><b>Nama:</b> {$user_pending['name']}</li>
                              <li><b>Email:</b> {$user_pending['email']}</li>
                              <li><b>Peran:</b> {$user_pending['role']}</li>
                              <li><b>Divisi:</b> {$user_pending['division']}</li>
                              </ul>
                              <p>Halo {$user_pending['name']}, pendaftaran Anda telah disetujui oleh admin.</p>
                              <p>Gunakan Account ID berikut untuk login:</p>
                              <h2><b>$account_id</b></h2>
                              <p>Atau scan barcode di bawah ini:</p>
                              <img src='cid:barcodeid' alt='Barcode Account ID'/>";
            $mail->send();
            echo "<h1>Persetujuan Berhasil!</h1><p>Akun untuk {$user_pending['email']} telah diaktifkan dan email konfirmasi telah dikirim.</p>";

        } catch (Exception $e) {
            echo "Akun berhasil diaktifkan, tetapi email konfirmasi gagal dikirim: {$mail->ErrorInfo}";
        }
    }
} else {
    echo "<h1>Token Tidak Valid</h1><p>Token ini tidak valid atau pendaftaran sudah diproses sebelumnya.</p>";
}

$stmt->close();
$conn->close();
?>