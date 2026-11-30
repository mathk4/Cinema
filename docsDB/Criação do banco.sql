-- ============================================================
-- DDL
-- ============================================================

-- ============================================================
-- TABLE
-- ============================================================

DROP DATABASE IF EXISTS cinema;
CREATE DATABASE cinema CHARACTER SET utf8mb4;
USE cinema;

CREATE TABLE cliente (
    id_cliente     INT AUTO_INCREMENT PRIMARY KEY,
    nome           VARCHAR(100) NOT NULL,
    email          VARCHAR(150) NOT NULL UNIQUE,
    senha_hash     VARCHAR(255) NOT NULL,         
    telefone       VARCHAR(20),
    nascimento     DATE NOT NULL,
    data_cadastro  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE genero (
    id_genero  INT AUTO_INCREMENT PRIMARY KEY,
    nome       VARCHAR(40) NOT NULL UNIQUE
);

CREATE TABLE filme (
    id_filme       INT AUTO_INCREMENT PRIMARY KEY,
    nome           VARCHAR(150) NOT NULL,
    duracao        INT NOT NULL,                       
    classificacao  VARCHAR(2) NOT NULL,                
    descricao      VARCHAR(500),
    CONSTRAINT chk_filme_duracao CHECK (duracao > 0),
    CONSTRAINT chk_filme_classificacao CHECK (classificacao IN ('L','10','12','14','16','18'))
);


CREATE TABLE filme_genero (
    id_filme   INT NOT NULL,
    id_genero  INT NOT NULL,
    PRIMARY KEY (id_filme, id_genero),
    FOREIGN KEY (id_filme)  REFERENCES filme (id_filme)   ON DELETE CASCADE,
    FOREIGN KEY (id_genero) REFERENCES genero (id_genero)
);

CREATE TABLE sala (
    id_sala  INT AUTO_INCREMENT PRIMARY KEY,
    numero   INT NOT NULL UNIQUE
);

CREATE TABLE assento (
    id_assento  INT AUTO_INCREMENT PRIMARY KEY,
    id_sala     INT NOT NULL,
    linha       CHAR(1) NOT NULL,
    coluna      INT NOT NULL,
    CONSTRAINT chk_assento_coluna CHECK (coluna > 0),
    UNIQUE (id_sala, linha, coluna),                   
    FOREIGN KEY (id_sala) REFERENCES sala (id_sala)
);

CREATE TABLE sessao (
    id_sessao   INT AUTO_INCREMENT PRIMARY KEY,
    id_filme    INT NOT NULL,
    id_sala     INT NOT NULL,
    data_hora   DATETIME NOT NULL,
    idioma      VARCHAR(30) NOT NULL,                  
    legenda     VARCHAR(30),                           
    formato     ENUM('2D','3D','IMAX') NOT NULL,
    preco_base  DECIMAL(8,2) NOT NULL,
    CONSTRAINT chk_sessao_preco CHECK (preco_base >= 0),
    FOREIGN KEY (id_filme) REFERENCES filme (id_filme),
    FOREIGN KEY (id_sala)  REFERENCES sala (id_sala)
);

CREATE TABLE compra (
    id_compra   INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente  INT NOT NULL,
    data_hora   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_cliente) REFERENCES cliente (id_cliente)
);

CREATE TABLE ingresso (
    id_ingresso  INT AUTO_INCREMENT PRIMARY KEY,
    id_compra    INT NOT NULL,
    id_sessao    INT NOT NULL,
    id_assento   INT NOT NULL,
    tipo         ENUM('inteira','meia') NOT NULL,
    preco        DECIMAL(8,2) NOT NULL DEFAULT 0,      
    CONSTRAINT chk_ingresso_preco CHECK (preco >= 0),
    UNIQUE (id_sessao, id_assento),                    
    FOREIGN KEY (id_compra)  REFERENCES compra (id_compra),
    FOREIGN KEY (id_sessao)  REFERENCES sessao (id_sessao),
    FOREIGN KEY (id_assento) REFERENCES assento (id_assento)
);



-- ALTER TABLE
ALTER TABLE filme
    ADD COLUMN capa          VARCHAR(255),              
    ADD COLUMN data_estreia  DATE NOT NULL;

ALTER TABLE cliente
    ADD CONSTRAINT chk_cliente_email CHECK (email LIKE '%_@_%');


-- ============================================================
-- VIEWS
-- ============================================================


-- Mostra os horarios, sala, formato e se e legendado
CREATE VIEW vw_sessoes_filme AS
SELECT
    s.id_sessao,
    s.id_filme,
    f.nome AS filme,
    DATE(s.data_hora) AS dia,
    s.data_hora,
    sa.numero AS sala,
    s.formato,
    s.idioma,
    s.legenda,
    CASE WHEN s.legenda IS NOT NULL THEN 'Legendado' ELSE 'Dublado' END AS audio,
    s.preco_base
FROM sessao s
JOIN filme f ON f.id_filme = s.id_filme
JOIN sala sa ON sa.id_sala = s.id_sala;

-- Mostra todos os assentos da sala da sessao, livres ou ocupados
CREATE VIEW vw_assentos_sessao AS
SELECT
    s.id_sessao,
    a.id_assento,
    a.linha,
    a.coluna,
    CASE WHEN i.id_ingresso IS NULL THEN 'livre' ELSE 'ocupado' END AS status
FROM sessao s
JOIN assento a ON a.id_sala = s.id_sala
LEFT JOIN ingresso i ON i.id_sessao = s.id_sessao AND i.id_assento = a.id_assento;

-- Mostra os ingressos comprados
CREATE VIEW vw_ingressos_cliente AS
SELECT
    c.id_cliente,
    c.id_compra,
    c.data_hora AS data_compra,
    f.nome AS filme,
    s.data_hora AS data_sessao,
    sa.numero AS sala,
    a.linha,
    a.coluna,
    i.tipo,
    i.preco
FROM compra c
JOIN ingresso i ON i.id_compra  = c.id_compra
JOIN sessao s   ON s.id_sessao  = i.id_sessao
JOIN filme f    ON f.id_filme   = s.id_filme
JOIN sala sa    ON sa.id_sala   = s.id_sala
JOIN assento a  ON a.id_assento = i.id_assento;

-- Resumo de cada compra
CREATE VIEW vw_compras_cliente AS
SELECT
    c.id_compra,
    c.id_cliente,
    c.data_hora,
    COUNT(i.id_ingresso) AS qtd_ingressos,
    SUM(i.preco) AS total
FROM compra c
JOIN ingresso i ON i.id_compra = c.id_compra
GROUP BY c.id_compra, c.id_cliente, c.data_hora;

-- ============================================================
-- FUNCTION
-- ============================================================

DELIMITER $$

-- Funcao: idade em anos completos. Usada na trigger de classificacao.
CREATE FUNCTION fn_idade(p_nascimento DATE)
RETURNS INT
NOT DETERMINISTIC NO SQL
BEGIN
    RETURN TIMESTAMPDIFF(YEAR, p_nascimento, CURDATE());
END$$

-- Funcao: preco do ingresso = preco_base da sessao (inteira) ou 50% (meia)
CREATE FUNCTION fn_preco_ingresso(p_id_sessao INT, p_tipo VARCHAR(10))
RETURNS DECIMAL(8,2)
READS SQL DATA
BEGIN
    DECLARE v_base DECIMAL(8,2);
    SELECT preco_base INTO v_base FROM sessao WHERE id_sessao = p_id_sessao;
    IF p_tipo = 'meia' THEN
        RETURN ROUND(v_base * 0.5, 2);
    END IF;
    RETURN v_base;
END$$

-- ============================================================
-- PROCEDURES
-- ============================================================

-- impede sessoes sobrepostas na mesma sala.
CREATE PROCEDURE sp_validar_sessao(IN p_id_sessao INT, IN p_id_filme INT, IN p_id_sala INT, IN p_data_hora DATETIME)
BEGIN
    DECLARE v_duracao   INT;
    DECLARE v_conflitos INT;

    SELECT duracao INTO v_duracao FROM filme WHERE id_filme = p_id_filme;

    SELECT COUNT(*) INTO v_conflitos
    FROM sessao s
    JOIN filme f ON f.id_filme = s.id_filme
    WHERE s.id_sala = p_id_sala
      AND s.id_sessao <> p_id_sessao                     -- na edicao, nao conflita consigo mesma
      AND p_data_hora < s.data_hora + INTERVAL (f.duracao + 15) MINUTE
      AND p_data_hora + INTERVAL (v_duracao + 15) MINUTE > s.data_hora;

    IF v_conflitos > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Ja existe sessao nessa sala neste horario';
    END IF;
END$$

-- A tela do filme é a consulta mais frequente do site e sempre filtra por filme + dia e ordena por horario. Com este indice o MySQL vai direto nas sessoes daquele filme naquele dia, ja na ordem certa
CREATE INDEX idx_sessao_filme_data ON sessao (id_filme, data_hora)$$

-- horarios de um filme em um dia
CREATE PROCEDURE sp_sessoes_do_dia(IN p_id_filme INT, IN p_dia DATE)
BEGIN
    SELECT
        s.id_sessao,
        s.data_hora,
        sa.numero AS sala,
        s.formato,
        CASE WHEN s.legenda IS NOT NULL THEN 'Legendado' ELSE 'Dublado' END AS audio,
        s.preco_base
    FROM sessao s
    JOIN sala sa ON sa.id_sala = s.id_sala
    WHERE s.id_filme = p_id_filme
      AND s.data_hora >= p_dia
      AND s.data_hora <  p_dia + INTERVAL 1 DAY
    ORDER BY s.data_hora;
END$$


-- Procedure de COMPRA (item 11: TRANSACAO com START TRANSACTION, COMMIT e ROLLBACK).
-- Recebe os assentos em JSON, ex.:
--   '[{"assento":1,"tipo":"inteira"},{"assento":2,"tipo":"meia"}]'
-- Ou TUDO e gravado, ou NADA: se qualquer ingresso falhar (assento ja vendido,
-- assento de outra sala, cliente menor de idade...), o handler de erro faz
-- ROLLBACK e desfaz a compra inteira; se tudo der certo, COMMIT grava.
--
-- Propriedades ACID envolvidas (para a apresentacao):
--  Atomicidade : a compra e todos os seus ingressos sao gravados juntos ou
--                nenhum e (ROLLBACK no handler). Nunca sobra compra pela metade.
--  Consistencia: PK, FK, UNIQUE, CHECK e triggers garantem que o banco so
--                passa de um estado valido para outro (assento da sala certa,
--                cliente com idade minima, sessao ainda nao iniciada).
--  Isolamento  : se duas pessoas tentam o mesmo assento ao mesmo tempo, o
--                indice UNIQUE (id_sessao, id_assento) faz a segunda esperar
--                e falhar com "duplicate entry"; a primeira venda nao e afetada.
--  Durabilidade: depois do COMMIT, os dados permanecem mesmo com queda do
--                servidor (InnoDB grava no redo log).
CREATE PROCEDURE sp_comprar_ingressos(
    IN p_id_cliente INT, IN p_id_sessao INT, IN p_itens JSON, OUT p_id_compra INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;                                        
    END;

    START TRANSACTION;

    INSERT INTO compra (id_cliente) VALUES (p_id_cliente);
    SET p_id_compra = LAST_INSERT_ID();

    INSERT INTO ingresso (id_compra, id_sessao, id_assento, tipo)
    SELECT p_id_compra, p_id_sessao, j.id_assento, j.tipo
    FROM JSON_TABLE(p_itens, '$[*]' COLUMNS (
            id_assento INT         PATH '$.assento',
            tipo       VARCHAR(10) PATH '$.tipo')) AS j;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nenhum assento informado';
    END IF;

    COMMIT;
END$$

DELIMITER ;


-- ============================================================
-- TRIGGERS
-- ============================================================


DELIMITER $$

-- Regra de integridade: sem sobreposicao de sessoes (INSERT e UPDATE)
CREATE TRIGGER trg_sessao_bi BEFORE INSERT ON sessao
FOR EACH ROW
BEGIN
    CALL sp_validar_sessao(NEW.id_sessao, NEW.id_filme, NEW.id_sala, NEW.data_hora);
END$$

CREATE TRIGGER trg_sessao_bu BEFORE UPDATE ON sessao
FOR EACH ROW
BEGIN
    CALL sp_validar_sessao(NEW.id_sessao, NEW.id_filme, NEW.id_sala, NEW.data_hora);
END$$

-- Regras de integridade do ingresso:
--   1. o assento precisa ser da sala da sessao (substitui o id_sala removido na 3FN)
--   2. nao vende ingresso de sessao que ja comecou
--   3. cliente precisa ter a idade da classificacao do filme
CREATE TRIGGER trg_ingresso_integridade BEFORE INSERT ON ingresso
FOR EACH ROW
BEGIN
    DECLARE v_sala_sessao  INT;
    DECLARE v_sala_assento INT;
    DECLARE v_inicio       DATETIME;
    DECLARE v_class        VARCHAR(2);
    DECLARE v_nasc         DATE;

    SELECT s.id_sala, s.data_hora, f.classificacao
      INTO v_sala_sessao, v_inicio, v_class
    FROM sessao s JOIN filme f ON f.id_filme = s.id_filme
    WHERE s.id_sessao = NEW.id_sessao;

    SELECT id_sala INTO v_sala_assento FROM assento WHERE id_assento = NEW.id_assento;

    SELECT cl.nascimento INTO v_nasc
    FROM compra c JOIN cliente cl ON cl.id_cliente = c.id_cliente
    WHERE c.id_compra = NEW.id_compra;

    IF v_sala_assento <> v_sala_sessao THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O assento nao pertence a sala desta sessao';
    END IF;

    IF v_inicio <= NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Sessao ja iniciada ou encerrada';
    END IF;

    IF v_class <> 'L' AND fn_idade(v_nasc) < CAST(v_class AS UNSIGNED) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cliente abaixo da classificacao indicativa do filme';
    END IF;
END$$

-- Calcula o preco do ingresso automaticamente
CREATE TRIGGER trg_ingresso_preco BEFORE INSERT ON ingresso
FOR EACH ROW FOLLOWS trg_ingresso_integridade
BEGIN
    SET NEW.preco = fn_preco_ingresso(NEW.id_sessao, NEW.tipo);
END$$

DELIMITER ;


-- ============================================================
-- DML
-- ============================================================

-- ----- INSERT (povoamento) -----
INSERT INTO genero (nome) VALUES
    ('Acao'), ('Comedia'), ('Drama'), ('Terror'), ('Animacao'), ('Ficcao Cientifica'),
    ('Aventura'), ('Suspense'), ('Crime');

-- Filmes reais. As datas de estreia sao FICTICIAS (relativas a hoje) so para
-- haver filmes "em cartaz" e "em breve" na demonstracao.
-- A capa e o link direto da imagem do poster (carregada da internet).
-- Os horarios das sessoes dependem das duracoes: filme 1 <= 165 min, filme 2 <= 105 min.
INSERT INTO filme (id_filme, nome, duracao, classificacao, descricao, capa, data_estreia) VALUES
    (1, 'Homem-Aranha: De Volta ao Lar', 133, '12', 'Peter Parker tenta equilibrar a vida de estudante com a de heroi sob a tutela de Tony Stark.', 'https://image.tmdb.org/t/p/w500/c24sv2weTHPsmDa7jEMN0m2P3RT.jpg', CURDATE() - INTERVAL 10 DAY),
    (2, 'Toy Story 4', 100, 'L', 'Woody reencontra Bo Peep e embarca numa viagem de estrada para salvar o novo brinquedo Forky.', 'https://image.tmdb.org/t/p/w500/w9kR8qbmQ01HwnvK4alvnQ2ca0L.jpg', CURDATE() - INTERVAL 5 DAY),
    (3, 'Interestelar', 169, '10', 'Um grupo de astronautas atravessa um buraco de minhoca em busca de um novo lar para a humanidade.', 'https://www.impawards.com/2014/posters/interstellar.jpg', CURDATE() - INTERVAL 3 DAY),
    (4, 'Corra!', 104, '16', 'Um jovem visita a familia da namorada e descobre que algo muito estranho acontece por la.', 'https://www.impawards.com/2017/posters/get_out.jpg', CURDATE() - INTERVAL 7 DAY),
    (5, 'Shrek', 90, 'L', 'Um ogro rabugento precisa resgatar uma princesa para recuperar o seu pantano.', 'https://image.tmdb.org/t/p/w500/iB64vpL3dIObOtMZgX3RqdVdQDc.jpg', CURDATE() - INTERVAL 20 DAY),
    (6, 'Pulp Fiction', 154, '18', 'Historias de criminosos de Los Angeles se cruzam em episodios violentos e cheios de humor negro.', 'https://image.tmdb.org/t/p/w500/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg', CURDATE() + INTERVAL 20 DAY);

INSERT INTO filme_genero (id_filme, id_genero) VALUES
    (1, 1), (1, 7),
    (2, 5), (2, 2), (2, 7),
    (3, 6), (3, 3), (3, 7),
    (4, 4), (4, 8),
    (5, 5), (5, 2),
    (6, 9), (6, 3);

INSERT INTO sala (numero) VALUES (1), (2), (3);

INSERT INTO assento (id_sala, linha, coluna)
WITH RECURSIVE
    linhas  (n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM linhas  WHERE n < 5),
    colunas (n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM colunas WHERE n < 8)
SELECT s.id_sala, ELT(l.n, 'A','B','C','D','E'), c.n
FROM sala s CROSS JOIN linhas l CROSS JOIN colunas c
ORDER BY s.id_sala, l.n, c.n;

INSERT INTO cliente (nome, email, senha_hash, telefone, nascimento) VALUES
    ('Ana Souza',    'ana@email.com',    '$2b$12$hashilustrativoAna',    '(47) 99999-1111', '1995-03-10'),
    ('Bruno Lima',   'bruno@email.com',  '$2b$12$hashilustrativoBruno',  '(47) 99999-2222', '1988-07-21'),
    ('Carla Mendes', 'carla@email.com',  '$2b$12$hashilustrativoCarla',  NULL,              '1990-12-02'),
    ('Diego Alves',  'diego@email.com',  '$2b$12$hashilustrativoDiego',  '(47) 99999-4444', '2012-05-10');   -- menor de idade

INSERT INTO sessao (id_filme, id_sala, data_hora, idioma, legenda, formato, preco_base) VALUES
    (1, 1, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '14:00:00'), 'Portugues', NULL,        '2D',   30.00),  -- id 1
    (1, 1, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '17:00:00'), 'Portugues', NULL,        '2D',   30.00),  -- id 2
    (1, 1, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '20:00:00'), 'Ingles',    'Portugues', '3D',   40.00),  -- id 3
    (2, 2, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '15:00:00'), 'Portugues', NULL,        '2D',   28.00),  -- id 4
    (2, 2, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '18:00:00'), 'Portugues', NULL,        '2D',   28.00),  -- id 5
    (4, 2, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '20:00:00'), 'Ingles',    'Portugues', '2D',   30.00),  -- id 6
    (3, 3, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '19:00:00'), 'Ingles',    'Portugues', 'IMAX', 50.00),  -- id 7
    (3, 3, TIMESTAMP(CURDATE() + INTERVAL 2 DAY, '19:00:00'), 'Ingles',    'Portugues', 'IMAX', 50.00),  -- id 8
    (1, 1, TIMESTAMP(CURDATE() + INTERVAL 2 DAY, '14:00:00'), 'Portugues', NULL,        '2D',   30.00);  -- id 9

CALL sp_comprar_ingressos(1, 1, '[{"assento":1,"tipo":"inteira"},{"assento":2,"tipo":"meia"}]', @compra1);
CALL sp_comprar_ingressos(2, 1, '[{"assento":3,"tipo":"inteira"}]',                              @compra2);
CALL sp_comprar_ingressos(3, 4, '[{"assento":41,"tipo":"inteira"}]',                             @compra3);
CALL sp_comprar_ingressos(3, 7, '[{"assento":81,"tipo":"inteira"},{"assento":82,"tipo":"inteira"}]', @compra4);
CALL sp_comprar_ingressos(2, 6, '[{"assento":42,"tipo":"inteira"}]',                             @compra5);

-- ----- UPDATE com WHERE -----
UPDATE sessao SET preco_base = 35.00 WHERE id_sessao = 2;

UPDATE cliente SET telefone = '(47) 98888-0000' WHERE id_cliente = 1;

-- ----- DELETE com WHERE -----
DELETE FROM sessao
WHERE id_sessao = 9
  AND NOT EXISTS (SELECT 1 FROM ingresso WHERE id_sessao = 9);

-- ----- SELECTs -----

-- WHERE + ORDER BY: filmes em breve
SELECT
    nome,
    classificacao,
    data_estreia
FROM filme
WHERE data_estreia > CURDATE()
ORDER BY data_estreia;

-- JOIN: horarios de um filme com sala e formato
SELECT
    f.nome,
    s.data_hora,
    sa.numero AS sala,
    s.formato,
    s.idioma
FROM filme f
JOIN sessao s ON s.id_filme = f.id_filme
JOIN sala sa  ON sa.id_sala = s.id_sala
WHERE f.id_filme = 1
ORDER BY s.data_hora;

-- JOIN em varias tabelas: ingressos de um cliente
SELECT
    f.nome,
    s.data_hora,
    sa.numero AS sala,
    a.linha,
    a.coluna,
    i.tipo,
    i.preco
FROM cliente cl
JOIN compra c   ON c.id_cliente = cl.id_cliente
JOIN ingresso i ON i.id_compra  = c.id_compra
JOIN sessao s   ON s.id_sessao  = i.id_sessao
JOIN filme f    ON f.id_filme   = s.id_filme
JOIN sala sa    ON sa.id_sala   = s.id_sala
JOIN assento a  ON a.id_assento = i.id_assento
WHERE cl.id_cliente = 1;

-- Subconsulta: sessoes com preco acima da media
SELECT
    id_sessao,
    id_filme,
    data_hora,
    preco_base
FROM sessao
WHERE preco_base > (SELECT AVG(preco_base) FROM sessao)
ORDER BY preco_base DESC;

-- Subconsulta: clientes que nunca compraram
SELECT
    nome,
    email
FROM cliente
WHERE id_cliente NOT IN (SELECT id_cliente FROM compra);

-- GROUP BY + HAVING: receita por filme (so filmes com mais de R$ 30)
SELECT
    f.nome,
    COUNT(i.id_ingresso) AS ingressos,
    SUM(i.preco) AS receita
FROM filme f
JOIN sessao s   ON s.id_filme  = f.id_filme
JOIN ingresso i ON i.id_sessao = s.id_sessao
GROUP BY f.id_filme, f.nome
HAVING SUM(i.preco) > 30
ORDER BY receita DESC;

-- Uso das views e procedures
SELECT * FROM vw_assentos_sessao WHERE id_sessao = 1 ORDER BY linha, coluna;   -- mapa de assentos
SELECT * FROM vw_ingressos_cliente WHERE id_cliente = 1;
SELECT * FROM vw_compras_cliente;
CALL sp_sessoes_do_dia(1, CURDATE() + INTERVAL 1 DAY);


-- ============================================================
-- DEMONSTRACAO DO INDICE (EXPLAIN)
-- ============================================================
-- O indice idx_sessao_filme_data ja foi criado acima, junto da sp_sessoes_do_dia. 
-- Aqui é mostrado o efeito dele. Com poucas sessoes a
-- diferenca nao aparece, entao é usado uma COPIA da tabela sessao com 200 mil
-- linhas (sessao_teste), apagada no final. A copia herda o indice e nao tem
-- triggers, entao a carga em massa nao e barrada pela regra de sobreposicao.
-- (EXPLAIN nao funciona em CALL, por isso repetimos o SELECT da procedure.)

CREATE TABLE sessao_teste LIKE sessao;

SET SESSION cte_max_recursion_depth = 250000;
INSERT INTO sessao_teste (id_filme, id_sala, data_hora, idioma, formato, preco_base)
WITH RECURSIVE seq (n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 200000)   -- 200 mil linhas
SELECT 1 + (n % 20), 1 + (n % 3),
       TIMESTAMP('2026-01-01') + INTERVAL n * 30 MINUTE,
       'Portugues', '2D', 30.00
FROM seq;
ANALYZE TABLE sessao_teste;

-- SEM o indice (IGNORE INDEX obriga o MySQL a nao usa-lo):
-- esperado type = ALL (le as 200 mil linhas) e Extra = "Using filesort".
EXPLAIN
SELECT id_sessao, data_hora
FROM sessao_teste IGNORE INDEX (idx_sessao_filme_data)
WHERE id_filme = 3
  AND data_hora >= '2027-03-01' AND data_hora < '2027-03-08'
ORDER BY data_hora;

-- COM o indice (o que a procedure faz de verdade):
-- esperado type = range, key = idx_sessao_filme_data, "rows" cai para poucas
-- dezenas e o "Using filesort" some (o indice ja entrega as linhas ordenadas).
EXPLAIN
SELECT id_sessao, data_hora
FROM sessao_teste
WHERE id_filme = 3
  AND data_hora >= '2027-03-01' AND data_hora < '2027-03-08'
ORDER BY data_hora;

DROP TABLE sessao_teste;



-- ============================================================
-- TESTES DAS REGRAS (descomente e rode UM por vez; cada um deve dar erro)
-- ============================================================

-- T1. Assento ja vendido na sessao (erro 1062 - duplicate entry; a compra faz ROLLBACK)
-- CALL sp_comprar_ingressos(2, 1, '[{"assento":1,"tipo":"inteira"}]', @x);
-- SELECT COUNT(*) FROM compra;   -- nao mudou: nenhuma compra "orfa" ficou salva

-- T2. Assento de outra sala (assento 41 e da sala 2; sessao 1 e na sala 1)
-- CALL sp_comprar_ingressos(2, 1, '[{"assento":41,"tipo":"inteira"}]', @x);

-- T3. Menor de idade em filme 16+ (Diego, cliente 4, sessao 6 = 'Corra!')
-- CALL sp_comprar_ingressos(4, 6, '[{"assento":43,"tipo":"inteira"}]', @x);

-- T4. Sessao ja iniciada
-- INSERT INTO sessao (id_filme, id_sala, data_hora, idioma, formato, preco_base)
-- VALUES (5, 3, NOW() - INTERVAL 1 DAY, 'Portugues', '2D', 25.00);
-- SET @passada = LAST_INSERT_ID();
-- CALL sp_comprar_ingressos(1, @passada, '[{"assento":83,"tipo":"inteira"}]', @x);

-- T5. Sessao sobreposta (sala 1 ja tem sessao amanha 14:00 ate 16:15)
-- INSERT INTO sessao (id_filme, id_sala, data_hora, idioma, formato, preco_base)
-- VALUES (5, 1, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '15:00:00'), 'Portugues', '2D', 25.00);