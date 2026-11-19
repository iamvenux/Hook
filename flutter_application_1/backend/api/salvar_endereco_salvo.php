<?php

header("Content-Type: application/json; charset=UTF-8");

require_once __DIR__ . "/../cors.php";
require_once __DIR__ . "/../conexao.php";

if ($_SERVER["REQUEST_METHOD"] !== "POST") {
    http_response_code(405);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "Método não permitido."
    ]);

    exit;
}

$conn->query("
    CREATE TABLE IF NOT EXISTS enderecos_salvos (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        usuario_id INT UNSIGNED NOT NULL,
        apelido VARCHAR(60) NOT NULL,
        tipo VARCHAR(20) NOT NULL DEFAULT 'outro',
        endereco VARCHAR(255) NOT NULL,
        lat DOUBLE NOT NULL,
        lng DOUBLE NOT NULL,
        created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_usuario (usuario_id)
    ) ENGINE=InnoDB
");

$dados = json_decode(file_get_contents("php://input"), true);

if (!is_array($dados)) {
    http_response_code(400);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "JSON inválido."
    ]);

    exit;
}

$usuarioId = intval($dados["usuario_id"] ?? 0);
$apelido = trim((string)($dados["apelido"] ?? ""));
$tipo = trim((string)($dados["tipo"] ?? "outro"));
$endereco = trim((string)($dados["endereco"] ?? ""));
$lat = $dados["lat"] ?? null;
$lng = $dados["lng"] ?? null;

// O id pode vir de um registro já salvo no servidor (atualiza) ou de um
// identificador criado só no aparelho para um endereço novo (nesse
// caso não existe linha com esse id, então viramos um INSERT).
$id = intval($dados["id"] ?? 0);

if ($usuarioId <= 0 || $apelido === "" || $endereco === "" ||
    $lat === null || $lng === null) {
    http_response_code(400);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "Dados inválidos."
    ]);

    exit;
}

if ($tipo === "") $tipo = "outro";

$lat = floatval($lat);
$lng = floatval($lng);

$conn->begin_transaction();

try {
    // "Casa" e "Trabalho" são únicos por usuário: salvar um novo
    // substitui o anterior do mesmo tipo (igual ao app já fazia
    // localmente).
    if ($tipo !== "outro") {
        $stmt = $conn->prepare("
            DELETE FROM enderecos_salvos
            WHERE usuario_id = ? AND tipo = ? AND id <> ?
        ");

        $stmt->bind_param("isi", $usuarioId, $tipo, $id);
        $stmt->execute();
    }

    $linhaExistente = false;

    if ($id > 0) {
        $stmt = $conn->prepare("
            SELECT id FROM enderecos_salvos
            WHERE id = ? AND usuario_id = ? LIMIT 1
        ");

        $stmt->bind_param("ii", $id, $usuarioId);
        $stmt->execute();

        $linhaExistente = $stmt->get_result()->num_rows > 0;
    }

    if ($linhaExistente) {
        $stmt = $conn->prepare("
            UPDATE enderecos_salvos
            SET apelido = ?, tipo = ?, endereco = ?, lat = ?, lng = ?
            WHERE id = ? AND usuario_id = ?
        ");

        $stmt->bind_param(
            "sssddii",
            $apelido,
            $tipo,
            $endereco,
            $lat,
            $lng,
            $id,
            $usuarioId
        );

        $stmt->execute();

        $idFinal = $id;
    } else {
        $stmt = $conn->prepare("
            INSERT INTO enderecos_salvos
                (usuario_id, apelido, tipo, endereco, lat, lng)
            VALUES (?, ?, ?, ?, ?, ?)
        ");

        $stmt->bind_param(
            "isssdd",
            $usuarioId,
            $apelido,
            $tipo,
            $endereco,
            $lat,
            $lng
        );

        $stmt->execute();

        $idFinal = $conn->insert_id;
    }

    $conn->commit();

    echo json_encode([
        "sucesso" => true,
        "mensagem" => "Endereço salvo.",
        "id" => (string)$idFinal
    ], JSON_UNESCAPED_UNICODE);
} catch (Throwable $e) {
    $conn->rollback();

    http_response_code(500);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "Não foi possível salvar o endereço."
    ]);
}
