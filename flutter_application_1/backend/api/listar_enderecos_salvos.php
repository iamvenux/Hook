<?php

header("Content-Type: application/json; charset=UTF-8");

require_once __DIR__ . "/../cors.php";
require_once __DIR__ . "/../conexao.php";

if ($_SERVER["REQUEST_METHOD"] !== "GET") {
    http_response_code(405);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "Método não permitido."
    ]);

    exit;
}

// Tabela criada sob demanda, como as outras do projeto.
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

$usuarioId = intval($_GET["usuario_id"] ?? 0);

if ($usuarioId <= 0) {
    http_response_code(400);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "usuario_id é obrigatório."
    ]);

    exit;
}

$stmt = $conn->prepare("
    SELECT id, apelido, tipo, endereco, lat, lng
    FROM enderecos_salvos
    WHERE usuario_id = ?
    ORDER BY id ASC
");

$stmt->bind_param("i", $usuarioId);
$stmt->execute();

$resultado = $stmt->get_result();
$lista = [];

while ($linha = $resultado->fetch_assoc()) {
    $lista[] = [
        "id" => (string)$linha["id"],
        "apelido" => $linha["apelido"],
        "tipo" => $linha["tipo"],
        "endereco" => $linha["endereco"],
        "lat" => floatval($linha["lat"]),
        "lng" => floatval($linha["lng"])
    ];
}

echo json_encode([
    "sucesso" => true,
    "enderecos" => $lista
], JSON_UNESCAPED_UNICODE);
