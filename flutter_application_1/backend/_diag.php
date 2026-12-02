<?php
header("Content-Type: text/plain; charset=UTF-8");
if (!in_array($_SERVER["REMOTE_ADDR"] ?? "", ["127.0.0.1", "::1"], true)) {
    http_response_code(403); echo "fora do localhost"; exit;
}
if (($_GET["token"] ?? "") !== "hk7f3a91") { http_response_code(403); echo "token"; exit; }
require_once __DIR__ . "/conexao.php";

echo "AGORA: " . date("Y-m-d H:i:s") . "\n\n== ULTIMAS SOLICITACOES ==\n";
$res = $conn->query(
  "SELECT id, status, cliente_id, motorista_id, latitude, longitude,
          tipo_reboque, created_at, updated_at
     FROM solicitacoes ORDER BY id DESC LIMIT 4"
);
while ($r = $res->fetch_assoc()) {
  printf("id=%s st=%s cli=%s mot=%s lat=%s lng=%s criada=%s atualizada=%s\n",
    $r["id"], $r["status"], $r["cliente_id"], $r["motorista_id"],
    var_export($r["latitude"], true), var_export($r["longitude"], true),
    $r["created_at"], $r["updated_at"] ?? "-");
}

echo "\n== MOTORISTAS (posicao) ==\n";
$res = $conn->query(
  "SELECT id, nome, disponivel, latitude_atual, longitude_atual, updated_at
     FROM usuarios WHERE tipo = 'motorista' ORDER BY id"
);
while ($r = $res->fetch_assoc()) {
  printf("id=%s %s disp=%s lat=%s lng=%s atualizado=%s\n",
    $r["id"], $r["nome"], $r["disponivel"],
    var_export($r["latitude_atual"], true), var_export($r["longitude_atual"], true),
    $r["updated_at"] ?? "-");
}

echo "\n== COLUNAS solicitacoes ==\n";
$res = $conn->query("SHOW COLUMNS FROM solicitacoes");
while ($r = $res->fetch_assoc()) { echo $r["Field"] . " "; }
echo "\n";
