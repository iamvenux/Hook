<?php

header("Content-Type: application/json; charset=UTF-8");

require_once __DIR__ . "/../cors.php";
require_once __DIR__ . "/../conexao.php";
require_once __DIR__ . "/../helpers/colunas_perfil.php";

garantirColunasPerfil($conn);

if ($_SERVER["REQUEST_METHOD"] !== "GET") {
    http_response_code(405);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "Método não permitido."
    ]);

    exit;
}

$motoristaId = intval($_GET["motorista_id"] ?? 0);

if ($motoristaId <= 0) {
    http_response_code(400);

    echo json_encode([
        "sucesso" => false,
        "mensagem" => "motorista_id é obrigatório."
    ]);

    exit;
}

// Atendimentos deste motorista, do mais recente para o mais antigo.
$stmt = $conn->prepare("
    SELECT
        s.id,
        s.tipo_reboque,
        s.forma_pagamento,
        s.precisa_troco,
        s.troco_para,
        s.endereco,
        s.valor_estimado,
        s.status,
        s.created_at,
        s.updated_at,

        v.tipo AS veiculo_tipo,
        v.marca,
        v.modelo,
        v.placa,
        v.cor,

        c.id AS cliente_id,
        c.nome AS cliente_nome,
        c.foto_url AS cliente_foto

    FROM solicitacoes s

    LEFT JOIN veiculos v
        ON v.id = s.veiculo_id

    LEFT JOIN usuarios c
        ON c.id = s.cliente_id

    WHERE s.motorista_id = ?

    ORDER BY s.created_at DESC
    LIMIT 100
");

$stmt->bind_param("i", $motoristaId);
$stmt->execute();

$resultado = $stmt->get_result();

$historico = [];
$totalRecebido = 0.0;
$concluidos = 0;

while ($row = $resultado->fetch_assoc()) {
    $valor = floatval($row["valor_estimado"]);

    if ($row["status"] === "concluido") {
        $totalRecebido += $valor;
        $concluidos++;
    }

    $historico[] = [
        "id" => intval($row["id"]),
        "tipo_reboque" => $row["tipo_reboque"],
        "forma_pagamento" => $row["forma_pagamento"],
        "precisa_troco" => isset($row["precisa_troco"])
            ? (bool)$row["precisa_troco"]
            : false,
        "troco_para" => $row["troco_para"] !== null
            ? floatval($row["troco_para"])
            : null,
        "endereco" => $row["endereco"],
        "valor_estimado" => $valor,
        "status" => $row["status"],
        "created_at" => $row["created_at"],
        "updated_at" => $row["updated_at"],

        "veiculo" => $row["marca"] !== null
            ? [
                "tipo" => $row["veiculo_tipo"],
                "marca" => $row["marca"],
                "modelo" => $row["modelo"],
                "placa" => $row["placa"],
                "cor" => $row["cor"]
            ]
            : null,

        "cliente" => $row["cliente_id"] !== null
            ? [
                "id" => intval($row["cliente_id"]),
                "nome" => $row["cliente_nome"],
                "foto_url" => $row["cliente_foto"]
            ]
            : null
    ];
}

echo json_encode([
    "sucesso" => true,
    "resumo" => [
        "concluidos" => $concluidos,
        "total_recebido" => round($totalRecebido, 2)
    ],
    "historico" => $historico
], JSON_UNESCAPED_UNICODE);
