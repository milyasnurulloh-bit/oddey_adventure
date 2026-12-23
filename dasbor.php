<?php

session_start();


if (!isset($_SESSION['login'])) {
    header("Location: login.php");
    exit;
}

include 'koneksi.php';
?>

<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Dashboard Admin - Data Mahasiswa</title>
</head>
<body>
    <h2>Dashboard Sistem Akademik</h2>
    <p>
        Selamat datang, <b><?php echo $_SESSION['nama']; ?></b> | 
        <a href="logout.php" onclick="return confirm('Yakin ingin keluar?')">Logout</a>
    </p>
    <hr>

    <a href="tambah_mhs.php">+ Tambah Mahasiswa</a>
    <br><br>

    <table border="1" cellpadding="8" cellspacing="0">
        <tr style="background-color: #0284c7; color: white;">
            <th>NIM</th>
            <th>Nama Lengkap</th>
            <th>Program Studi</th>
            <th>Angkatan</th>
            <th>Aksi</th>
        </tr>

        <?php
        $result = mysqli_query($conn, "SELECT * FROM mahasiswa");
        while ($row = mysqli_fetch_assoc($result)) {
            echo "<tr>";
            echo "<td>" . $row['nim'] . "</td>";
            echo "<td>" . $row['nama_lengkap'] . "</td>";
            echo "<td>" . $row['program_studi'] . "</td>";
            echo "<td>" . $row['angkatan'] . "</td>";
            echo "<td>
                    <a href='edit.php?nim=" . $row['nim'] . "'>Edit</a> | 
                    <a href='hapus.php?nim=" . $row['nim'] . "' onclick=\"return confirm('Hapus data ini?')\">Hapus</a>
                  </td>";
            echo "</tr>";
        }
        ?>
    </table>
</body>
</html>