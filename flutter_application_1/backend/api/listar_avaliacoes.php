<?php

header("Content-Type: application/json; charset=UTF-8");

require_once __DIR__ . "/../cors.php";
require_once __DIR__ . "/../conexao.php";

if ($_SERVER["REQUEST_METHOD"] !== "GET") {
    http_response_code(405);
    echo json_encode(["sucesso" => false, "mensagem" => "Método não permitido."]);
    exit;
}

$usuarioId = intval($_GET["usuario_id"] ?? 0);

if ($usuarioId <= 0) {
    http_response_code(400);
    echo json_encode(["sucesso" => false, "mensagem" => "usuario_id é obrigatório."]);
    exit;
}

// Mesma tabela criada por avaliar_solicitacao.php (pode ainda não existir).
$conn->query(
    "CREATE TABLE IF NOT EXISTS avaliacoes_atendimento (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        solicitacao_id INT UNSIGNED NOT NULL,
        avaliador_id INT UNSIGNED NOT NULL,
        avaliado_id INT UNSIGNED NOT NULL,
        nota TINYINT UNSIGNED NOT NULL,
        comentario VARCHAR(300) NULL,
        created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY uq_avaliador (solicitacao_id, avaliador_id)
    ) ENGINE=InnoDB"
);

// Privacidade: só a MÉDIA do que a pessoa recebeu (sem quem avaliou
// nem o que escreveu) e as avaliações que ELA mesma deu.
$stmt = $conn->prepare(
    "SELECT COUNT(*) AS total, AVG(nota) AS media
       FROM avaliacoes_atendimento WHERE avaliado_id = ?"
);
$stmt->bind_param("i", $usuarioId);
$stmt->execute();
$rec = $stmt->get_result()->fetch_assoc();

// Para quem foi cada avaliação que a própria pessoa deu (nome de
// quem recebeu). Isso é diferente de mostrar quem avaliou ELA: aqui
// é só a avaliação que ela mesma deu, então o nome do outro lado é
// informação dela própria, não do outro.
$stmt = $conn->prepare(
    "SELECT a.nota, a.comentario, a.created_at,
            u.nome AS avaliado_nome
       FROM avaliacoes_atendimento a
       LEFT JOIN usuarios u ON u.id = a.avaliado_id
      WHERE a.avaliador_id = ?
      ORDER BY a.created_at DESC, a.id DESC
      LIMIT 50"
);
$stmt->bind_param("i", $usuarioId);
$stmt->execute();
$res = $stmt->get_result();

$dadas = [];

while ($row = $res->fetch_assoc()) {
    $dadas[] = [
        "nota" => intval($row["nota"]),
        "comentario" => $row["comentario"],
        "created_at" => $row["created_at"],
        "avaliado_nome" => $row["avaliado_nome"]
    ];
}

echo json_encode([
    "sucesso" => true,
    "recebidas" => [
        "total" => intval($rec["total"] ?? 0),
        "media" => $rec["media"] !== null ? round(floatval($rec["media"]), 1) : null
    ],
    "dadas" => $dadas
], JSON_UNESCAPED_UNICODE);
