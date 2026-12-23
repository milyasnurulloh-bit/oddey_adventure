
<?php
session_start();
include 'koneksi.php';

// Jika sudah login, langsung ke dashboard
if (isset($_SESSION['login'])) {
    header("Location: dashboard.php");
    exit;
}

$pesan_error = "";

if (isset($_POST['btn_login'])) {

    $username = $_POST['username'];
    $sandi = $_POST['sandi'];

    // Menggunakan prepared statement
    $query = "SELECT * FROM users WHERE username = ? AND sandi = ?";

    $stmt = mysqli_prepare($conn, $query);
    mysqli_stmt_bind_param($stmt, "ss", $username, $sandi);
    mysqli_stmt_execute($stmt);

    $result = mysqli_stmt_get_result($stmt);

    if (mysqli_num_rows($result) === 1) {

        $data_user = mysqli_fetch_assoc($result);

        $_SESSION['login'] = true;
        $_SESSION['nama'] = $data_user['nama'];
        $_SESSION['id'] = $data_user['id'];

        header("Location: dashboard.php");
        exit;

    } else {
        $pesan_error = "Username atau kata sandi salah!";
    }

    mysqli_stmt_close($stmt);
}
?>

<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Login Sistem Akademik</title>

    <style>
        body {
            font-family: Arial, sans-serif;
            background: #f1f5f9;
            padding: 50px;
        }

        .box-login {
            background: white;
            max-width: 350px;
            margin: 0 auto;
            padding: 25px;
            border-radius: 8px;
            box-shadow: 0 4px 10px rgba(0,0,0,0.1);
        }

        input {
            width: 100%;
            padding: 10px;
            margin: 8px 0 15px 0;
            box-sizing: border-box;
        }

        button {
            width: 100%;
            padding: 10px;
            background: #0284c7;
            color: white;
            border: none;
            font-weight: bold;
            cursor: pointer;
        }

        button:hover {
            background: #0369a1;
        }

        .error {
            color: #dc2626;
            font-weight: bold;
            margin-bottom: 15px;
        }
    </style>
</head>

<body>

    <div class="box-login">

        <h2>Login Admin</h2>

        <?php
        if ($pesan_error != "") {
            echo "<p class='error'>$pesan_error</p>";
        }
        ?>

        <form action="" method="POST">

            <label>Username:</label>
            <input
                type="text"
                name="username"
                placeholder="Masukkan username"
                required
            >

            <label>Kata Sandi:</label>
            <input
                type="password"
                name="sandi"
                placeholder="Masukkan kata sandi"
                required
            >

            <button type="submit" name="btn_login">
                Masuk
            </button>

        </form>

    </div>

</body>
</html>
