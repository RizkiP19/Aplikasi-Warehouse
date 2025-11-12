<?php
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");

// --- Konfigurasi Database ---
$host = "localhost";
$db_user = "root";
$db_pass = "";
$db_name = "picker_db";
$conn = new mysqli($host, $db_user, $db_pass, $db_name);
if ($conn->connect_error) { die("Koneksi Gagal: " . $conn->connect_error); }

// --- Ambil Parameter Filter ---
$division = $_GET['division'] ?? 'b2b';
$start_date = $_GET['startDate'] ?? '';
$end_date = $_GET['endDate'] ?? '';

$picking_details_table = "picking_details_" . $division;
$checking_details_table = "checking_details_" . $division;

// --- Fungsi untuk membangun klausa WHERE tanggal (tidak berubah) ---
function getDateWhereClause($table_alias, $start, $end) {
    if (!empty($start) && !empty($end)) {
        return " AND DATE($table_alias.scanned_at) BETWEEN '$start' AND '$end'";
    }
    return "";
}

// --- PERUBAHAN UTAMA: Logika Kalkulasi Performa ---

// --- Kalkulasi Performa Picker ---
$picker_sql = "
    SELECT
        u.name as picker_name,
        SUM(stats.qty_per_day) as total_qty,
        SUM(stats.duration_seconds_per_day) as total_seconds
    FROM (
        -- Subquery ini menghitung total Qty dan Durasi per HARI untuk setiap picker
        SELECT
            picker_id,
            DATE(scanned_at) as work_date,
            COUNT(id) as qty_per_day,
            TIMESTAMPDIFF(SECOND, MIN(scanned_at), MAX(scanned_at)) as duration_seconds_per_day
        FROM $picking_details_table
        WHERE 1=1" . getDateWhereClause($picking_details_table, $start_date, $end_date) . "
        GROUP BY picker_id, work_date
    ) as stats
    JOIN users u ON stats.picker_id = u.account_id
    GROUP BY stats.picker_id, u.name
";

$picker_result = $conn->query($picker_sql);
$picker_performance = [];
if ($picker_result) {
    while($row = $picker_result->fetch_assoc()) {
        $picker_performance[] = $row;
    }
}

// --- Kalkulasi Performa Checker ---
$checker_sql = "
    SELECT
        u.name as checker_name,
        SUM(stats.qty_per_day) as total_qty,
        SUM(stats.duration_seconds_per_day) as total_seconds
    FROM (
        -- Subquery ini menghitung total Qty dan Durasi per HARI untuk setiap checker
        SELECT
            checker_id,
            DATE(scanned_at) as work_date,
            COUNT(id) as qty_per_day,
            TIMESTAMPDIFF(SECOND, MIN(scanned_at), MAX(scanned_at)) as duration_seconds_per_day
        FROM $checking_details_table
        WHERE 1=1" . getDateWhereClause($checking_details_table, $start_date, $end_date) . "
        GROUP BY checker_id, work_date
    ) as stats
    JOIN users u ON stats.checker_id = u.account_id
    GROUP BY stats.checker_id, u.name
";

$checker_result = $conn->query($checker_sql);
$checker_performance = [];
if ($checker_result) {
    while($row = $checker_result->fetch_assoc()) {
        $checker_performance[] = $row;
    }
}

// Gabungkan hasilnya (tidak berubah)
$response = [
    'picker_performance' => $picker_performance,
    'checker_performance' => $checker_performance
];

echo json_encode($response);
$conn->close();
?>