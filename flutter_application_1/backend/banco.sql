-- ─────────────────────────────────────────────
-- Hook — Schema do banco de dados (MySQL)
-- Escopo: reboque (Guincho Leve/Pesado), cliente e motorista,
-- pagamento Pix/Dinheiro com troco, avaliação com nota + comentário,
-- mensagens do atendimento, endereços salvos e verificação por e-mail.
--
-- Gerado em 02/12/2026 a partir da leitura de TODOS os arquivos de
-- backend/api/*.php (cada INSERT/UPDATE/SELECT foi conferido), substituindo
-- o banco.sql antigo (que só tinha o esqueleto inicial do projeto).
-- ─────────────────────────────────────────────

CREATE DATABASE IF NOT EXISTS hook_db
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE hook_db;

-- ─────────────────────────────────────────────
-- usuarios — clientes e motoristas na mesma tabela,
-- diferenciados pela coluna `tipo`.
-- ─────────────────────────────────────────────
CREATE TABLE usuarios (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nome          VARCHAR(150)      NOT NULL,
  email         VARCHAR(150)      NOT NULL UNIQUE,
  senha_hash    VARCHAR(255)      NOT NULL,
  tipo          ENUM('cliente', 'motorista') NOT NULL,
  telefone      VARCHAR(20)       NULL,

  -- só usado quando tipo = 'motorista'
  placa_guincho VARCHAR(10)       NULL,
  tipo_guincho  ENUM('Leve', 'Pesado') NULL,
  disponivel    TINYINT(1)        NOT NULL DEFAULT 0,
  latitude_atual  DECIMAL(10, 7)  NULL,
  longitude_atual DECIMAL(10, 7)  NULL,

  foto_url      VARCHAR(255)      NULL,
  api_token     VARCHAR(64)       NULL,

  -- confirmação de e-mail no cadastro (criar_conta.php / verificar_email.php)
  email_verificado          TINYINT(1)       NOT NULL DEFAULT 0,
  codigo_verificacao_hash   VARCHAR(255)     NULL,
  codigo_verificacao_expira DATETIME         NULL,

  -- recuperação de senha (solicitar_recuperacao_senha.php / redefinir_senha.php)
  codigo_recuperacao_hash   VARCHAR(255)     NULL,
  codigo_recuperacao_expira DATETIME         NULL,

  -- troca de e-mail (solicitar_troca_email.php / confirmar_troca_email.php)
  email_pendente             VARCHAR(150)    NULL,
  email_pendente_hash        VARCHAR(255)    NULL,
  email_pendente_expira      DATETIME        NULL,
  email_pendente_tentativas  TINYINT UNSIGNED NOT NULL DEFAULT 0,

  created_at    DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME          NULL ON UPDATE CURRENT_TIMESTAMP,

  INDEX idx_usuarios_tipo (tipo),
  INDEX idx_usuarios_api_token (api_token)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- veiculos — um cliente pode ter vários veículos
-- ─────────────────────────────────────────────
CREATE TABLE veiculos (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  usuario_id   INT UNSIGNED      NOT NULL,
  tipo         ENUM('Carro', 'Moto', 'SUV') NOT NULL DEFAULT 'Carro',
  marca        VARCHAR(60)       NOT NULL,
  modelo       VARCHAR(60)       NOT NULL,
  ano          SMALLINT UNSIGNED NULL,
  -- sem UNIQUE: a mesma placa pode existir em contas diferentes
  -- (ex.: duas pessoas donas do mesmo carro); o id é o que distingue.
  placa        VARCHAR(10)       NOT NULL,
  cor          VARCHAR(30)       NULL,

  -- exclusão lógica (excluir_veiculo.php) e veículo padrão (definir_veiculo_padrao.php)
  ativo        TINYINT(1)        NOT NULL DEFAULT 1,
  padrao       TINYINT(1)        NOT NULL DEFAULT 0,

  created_at   DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT fk_veiculos_usuario
    FOREIGN KEY (usuario_id) REFERENCES usuarios(id)
    ON DELETE CASCADE,

  INDEX idx_veiculos_usuario (usuario_id)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- solicitacoes — cada pedido de reboque
-- ─────────────────────────────────────────────
CREATE TABLE solicitacoes (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  cliente_id      INT UNSIGNED  NOT NULL,
  motorista_id    INT UNSIGNED  NULL,
  veiculo_id      INT UNSIGNED  NOT NULL,

  tipo_reboque    ENUM('Guincho Leve', 'Guincho Pesado') NOT NULL,
  forma_pagamento ENUM('Pix', 'Dinheiro') NOT NULL,

  -- troco, só faz sentido com forma_pagamento = 'Dinheiro'
  precisa_troco   TINYINT(1)    NOT NULL DEFAULT 0,
  troco_para      DECIMAL(10, 2) NULL,

  endereco        VARCHAR(255)  NOT NULL,
  latitude        DECIMAL(10, 7) NOT NULL,
  longitude       DECIMAL(10, 7) NOT NULL,

  valor_estimado  DECIMAL(10, 2) NOT NULL,

  -- coluna legada: ainda é lida em buscar_solicitacoes.php, mas nenhuma tela
  -- grava nela hoje (era da versão antiga com pneu/combustível/bateria)
  descricao       VARCHAR(500)  NULL,

  status          ENUM('buscando', 'aceito', 'a_caminho', 'no_local',
                       'em_atendimento', 'concluido', 'cancelado')
                  NOT NULL DEFAULT 'buscando',

  created_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      DATETIME      NULL ON UPDATE CURRENT_TIMESTAMP,

  CONSTRAINT fk_solicitacoes_cliente
    FOREIGN KEY (cliente_id) REFERENCES usuarios(id),
  CONSTRAINT fk_solicitacoes_motorista
    FOREIGN KEY (motorista_id) REFERENCES usuarios(id),
  CONSTRAINT fk_solicitacoes_veiculo
    FOREIGN KEY (veiculo_id) REFERENCES veiculos(id),

  INDEX idx_solicitacoes_status (status),
  INDEX idx_solicitacoes_cliente (cliente_id),
  INDEX idx_solicitacoes_motorista (motorista_id)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- mensagens — chat entre cliente e motorista dentro de uma solicitação
-- (enviar_mensagem.php / listar_mensagens.php)
-- ─────────────────────────────────────────────
CREATE TABLE mensagens (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  solicitacao_id INT UNSIGNED  NOT NULL,
  remetente_id   INT UNSIGNED  NOT NULL,
  mensagem       VARCHAR(1000) NOT NULL,
  created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT fk_mensagens_solicitacao
    FOREIGN KEY (solicitacao_id) REFERENCES solicitacoes(id)
    ON DELETE CASCADE,
  CONSTRAINT fk_mensagens_remetente
    FOREIGN KEY (remetente_id) REFERENCES usuarios(id),

  INDEX idx_mensagens_solicitacao (solicitacao_id)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- avaliacoes_atendimento — nota (1 a 5) + comentário opcional,
-- cliente avalia o motorista e o motorista avalia o cliente, uma avaliação
-- por pessoa por atendimento. Privacidade: listar_avaliacoes.php só mostra
-- a MÉDIA de quem a pessoa recebeu (nunca quem avaliou) e o que ELA deu.
-- (avaliar_solicitacao.php / listar_avaliacoes.php)
-- ─────────────────────────────────────────────
CREATE TABLE avaliacoes_atendimento (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  solicitacao_id INT UNSIGNED  NOT NULL,
  avaliador_id   INT UNSIGNED  NOT NULL,
  avaliado_id    INT UNSIGNED  NOT NULL,
  nota           TINYINT UNSIGNED NOT NULL,
  comentario     VARCHAR(300)  NULL,
  created_at     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT fk_avaliacoes_solicitacao
    FOREIGN KEY (solicitacao_id) REFERENCES solicitacoes(id)
    ON DELETE CASCADE,
  CONSTRAINT fk_avaliacoes_avaliador
    FOREIGN KEY (avaliador_id) REFERENCES usuarios(id),
  CONSTRAINT fk_avaliacoes_avaliado
    FOREIGN KEY (avaliado_id) REFERENCES usuarios(id),

  CONSTRAINT chk_nota CHECK (nota BETWEEN 1 AND 5),

  UNIQUE KEY uq_avaliador (solicitacao_id, avaliador_id),
  INDEX idx_avaliacoes_avaliado (avaliado_id)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- enderecos_salvos — "Casa", "Trabalho" e outros endereços favoritos
-- do cliente (salvar_endereco_salvo.php / listar_enderecos_salvos.php /
-- remover_endereco_salvo.php)
-- ─────────────────────────────────────────────
CREATE TABLE enderecos_salvos (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  usuario_id INT UNSIGNED NOT NULL,
  apelido    VARCHAR(60)  NOT NULL,
  tipo       VARCHAR(20)  NOT NULL DEFAULT 'outro',
  endereco   VARCHAR(255) NOT NULL,
  lat        DOUBLE       NOT NULL,
  lng        DOUBLE       NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT fk_enderecos_usuario
    FOREIGN KEY (usuario_id) REFERENCES usuarios(id)
    ON DELETE CASCADE,

  INDEX idx_usuario (usuario_id)
) ENGINE=InnoDB;

-- ─────────────────────────────────────────────
-- Contas de teste para a apresentação — já com e-mail confirmado
-- (email_verificado = 1), então entram direto, sem precisar do passo
-- de código por e-mail. Senha das duas: teste123
-- ─────────────────────────────────────────────

-- Cliente de teste: Wesley Washington
INSERT INTO usuarios (
  nome, email, senha_hash, tipo, telefone, email_verificado
) VALUES (
  'Wesley Washington',
  'wesley.teste@hook.com',
  '$2y$10$pSw9.YbfxAPqPssoGgTZZ.8ZZeCibLFjlkEPD68sBw0KRQ/g0pUeC',
  'cliente',
  '11999990001',
  1
);

-- Motorista de teste: Livia Ferreira
INSERT INTO usuarios (
  nome, email, senha_hash, tipo, telefone,
  placa_guincho, tipo_guincho, disponivel, email_verificado
) VALUES (
  'Livia Ferreira',
  'livia.teste@hook.com',
  '$2y$10$D2YLPkAZ2AIZfZOrm9HFeuHQwq3kNYJa7NnPvqwBBfrG2idNQd5DS',
  'motorista',
  '11999990002',
  'TST1234',
  'Leve',
  1,
  1
);

-- Veículo do cliente de teste, já como padrão (usuario_id = 1, o Wesley
-- acima — como são os 2 primeiros INSERTs do banco, os ids batem certinho
-- numa importação limpa).
INSERT INTO veiculos (
  usuario_id, tipo, marca, modelo, ano, placa, cor, ativo, padrao
) VALUES (
  1, 'Carro', 'Volkswagen', 'Fox', 2008, 'ABC1D25', 'Prata', 1, 1
);
