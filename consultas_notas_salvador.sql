-- =====================================================================
-- Notas fiscais pagas pela Prefeitura de Salvador em 2025
-- Fonte: Portal da Transparência de Salvador (página Notas Fiscais)
-- Banco: MariaDB 10.4 (compatível com MySQL 8)
--
-- Caminho dos dados:
--   CSV do portal -> entrada_notas -> notas_limpas -> notas_unicas
--   -> vw_base_excel -> Excel (dashboard)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS projetodados CHARACTER SET utf8mb4;
USE projetodados;

-- ---------------------------------------------------------------------
-- 1. Tabela de entrada, com todas as colunas como texto
--    O primeiro import, com tipos escolhidos automaticamente, estragou
--    os dados (fornecedor nulo, CNPJ e valores cortados). Com tudo como
--    texto, o CSV entra inteiro e a conversão é feita depois, em SQL.
--    O CSV foi carregado pelo Table Data Import Wizard do Workbench,
--    na opção "Use existing table", com codificação utf-8.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS entrada_notas (
  unidade_gestora   VARCHAR(200),
  fornecedor        VARCHAR(255),
  municipio         VARCHAR(120),
  cpf_cnpj          VARCHAR(30),
  numero_nota       VARCHAR(60),
  codigo_validacao  VARCHAR(100),
  data_emissao      VARCHAR(30),
  valor_total       VARCHAR(40),
  ordem_bancaria    VARCHAR(40),
  data_pagamento    VARCHAR(30)
) CHARACTER SET utf8mb4;

-- Conferência da importação: 48.610 linhas e nenhum campo fora do padrão
SELECT
  COUNT(*) AS linhas,
  SUM(COALESCE(fornecedor, '') = '')                      AS sem_fornecedor,
  SUM(COALESCE(data_emissao, '')   NOT LIKE '__/__/____') AS emissao_estranha,
  SUM(COALESCE(data_pagamento, '') NOT LIKE '__/__/____') AS pagamento_estranho,
  SUM(COALESCE(valor_total, '')    NOT LIKE '%,__')       AS valor_estranho
FROM entrada_notas;

-- ---------------------------------------------------------------------
-- 2. Limpeza: texto vira data e número
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS notas_limpas;

CREATE TABLE notas_limpas AS
SELECT
  TRIM(SUBSTRING_INDEX(unidade_gestora, ' - ', 1))     AS ug_codigo,
  TRIM(SUBSTRING(unidade_gestora,
       LOCATE(' - ', unidade_gestora) + 3))            AS secretaria,
  UPPER(TRIM(fornecedor))                              AS fornecedor,
  UPPER(TRIM(municipio))                               AS municipio,
  TRIM(cpf_cnpj)                                       AS documento,
  TRIM(LEADING '0' FROM TRIM(numero_nota))             AS numero,
  TRIM(codigo_validacao)                               AS codigo_validacao,
  STR_TO_DATE(TRIM(data_emissao), '%d/%m/%Y')          AS data_emissao,
  -- "17.260,00" -> 17260.00
  CAST(REPLACE(REPLACE(TRIM(valor_total), '.', ''), ',', '.')
       AS DECIMAL(15,2))                               AS valor,
  TRIM(ordem_bancaria)                                 AS ordem_bancaria,
  STR_TO_DATE(TRIM(data_pagamento), '%d/%m/%Y')        AS data_pagamento
FROM entrada_notas;

-- ---------------------------------------------------------------------
-- 3. Investigação das notas repetidas
--    Resultado: 48.610 linhas, mas só 35.980 notas diferentes (26% de
--    repetição). Nenhuma nota aparece em mais de uma secretaria; parte
--    das repetições vem de mais de uma ordem bancária.
-- ---------------------------------------------------------------------
SELECT
  COUNT(*) AS linhas,
  COUNT(DISTINCT documento, numero, codigo_validacao) AS notas_unicas,
  COUNT(DISTINCT documento, numero, codigo_validacao,
                 ug_codigo) AS nota_por_secretaria,
  COUNT(DISTINCT documento, numero, codigo_validacao,
                 ug_codigo, ordem_bancaria) AS nota_secretaria_ordem
FROM notas_limpas;

-- As repetições têm sempre o mesmo valor? (só 1 nota tinha valores diferentes)
SELECT fornecedor, numero, codigo_validacao,
       COUNT(*) AS linhas, MIN(valor) AS menor, MAX(valor) AS maior
FROM notas_limpas
GROUP BY documento, fornecedor, numero, codigo_validacao
HAVING COUNT(DISTINCT valor) > 1;

-- ---------------------------------------------------------------------
-- 4. Uma linha por nota
--    Na única nota com dois valores (nº 19870), foi mantido o maior.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS notas_unicas;

CREATE TABLE notas_unicas (
  id INT AUTO_INCREMENT PRIMARY KEY
) AS
SELECT
  MAX(ug_codigo)                  AS ug_codigo,
  MAX(secretaria)                 AS secretaria,
  documento,
  MAX(fornecedor)                 AS fornecedor,
  MAX(municipio)                  AS municipio,
  numero,
  codigo_validacao,
  MIN(data_emissao)               AS data_emissao,
  MAX(valor)                      AS valor,
  MIN(data_pagamento)             AS primeiro_pagamento,
  COUNT(DISTINCT ordem_bancaria)  AS qtd_ordens
FROM notas_limpas
GROUP BY documento, numero, codigo_validacao;

-- Antes e depois
SELECT 'antes' AS situacao, COUNT(*) AS linhas, SUM(valor) AS total
FROM notas_limpas
UNION ALL
SELECT 'depois', COUNT(*), SUM(valor)
FROM notas_unicas;

-- ---------------------------------------------------------------------
-- 5. Correção de acentos ("SaÃºde" -> "Saúde")
--    LIKE BINARY é necessário: o LIKE comum ignora acentos e trataria
--    "Ã" como "A", o que pegaria quase todas as linhas.
-- ---------------------------------------------------------------------
SET SQL_SAFE_UPDATES = 0;

UPDATE notas_unicas
SET secretaria = CONVERT(CAST(CONVERT(secretaria USING latin1) AS BINARY) USING utf8mb4)
WHERE secretaria LIKE BINARY '%Ã%';

UPDATE notas_unicas
SET fornecedor = CONVERT(CAST(CONVERT(fornecedor USING latin1) AS BINARY) USING utf8mb4)
WHERE fornecedor LIKE BINARY '%Ã%';

UPDATE notas_unicas
SET municipio = CONVERT(CAST(CONVERT(municipio USING latin1) AS BINARY) USING utf8mb4)
WHERE municipio LIKE BINARY '%Ã%';

SET SQL_SAFE_UPDATES = 1;

SELECT COUNT(*) AS quebrados_depois
FROM notas_unicas
WHERE CONCAT(secretaria, fornecedor, municipio) LIKE BINARY '%Ã%';

-- ---------------------------------------------------------------------
-- 6. Perguntas de análise
-- ---------------------------------------------------------------------
SET lc_time_names = 'pt_BR';

-- P1. Quantas notas, quanto somam e qual o valor médio?
SELECT
  COUNT(*)                   AS notas,
  COUNT(DISTINCT documento)  AS fornecedores,
  SUM(valor)                 AS total,
  ROUND(AVG(valor), 2)       AS valor_medio
FROM notas_unicas;

-- P2. Quanto foi pago em cada mês (pela data de emissão)?
SELECT
  MONTH(data_emissao)      AS num_mes,
  MONTHNAME(data_emissao)  AS mes,
  COUNT(*)                 AS notas,
  SUM(valor)               AS total
FROM notas_unicas
GROUP BY num_mes, mes
ORDER BY num_mes;

-- P3. Quais os 10 fornecedores que mais receberam? (agrupado por CNPJ)
SELECT
  fornecedor,
  COUNT(*)   AS notas,
  SUM(valor) AS total
FROM notas_unicas
GROUP BY documento, fornecedor
ORDER BY total DESC
LIMIT 10;

-- P4. Quanto cada secretaria representa do total?
SELECT
  secretaria,
  COUNT(*)   AS notas,
  SUM(valor) AS total,
  ROUND(100 * SUM(valor) / SUM(SUM(valor)) OVER (), 2) AS percentual
FROM notas_unicas
GROUP BY ug_codigo, secretaria
ORDER BY total DESC;

-- P5. Quanto cada mês variou em relação ao anterior?
WITH mensal AS (
  SELECT
    MONTH(data_emissao) AS mes,
    SUM(valor)          AS total
  FROM notas_unicas
  GROUP BY MONTH(data_emissao)
)
SELECT
  mes,
  total,
  LAG(total) OVER (ORDER BY mes) AS mes_anterior,
  ROUND(100 * (total / LAG(total) OVER (ORDER BY mes) - 1), 1) AS variacao_pct
FROM mensal
ORDER BY mes;

-- ---------------------------------------------------------------------
-- 7. View lida pelo Excel
--    Pessoas físicas aparecem como "Pessoa física" (nome e CPF).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_base_excel AS
SELECT
  id                                        AS id_nota,
  secretaria,
  IF(CHAR_LENGTH(documento) = 18, fornecedor, 'Pessoa física') AS fornecedor,
  IF(CHAR_LENGTH(documento) = 18, documento,  'Pessoa física') AS cnpj,
  municipio,
  IF(municipio = 'SALVADOR', 'Salvador', 'Fora de Salvador')  AS origem,
  numero                                    AS numero_nota,
  data_emissao,
  ELT(MONTH(data_emissao),
      '01-Jan','02-Fev','03-Mar','04-Abr','05-Mai','06-Jun',
      '07-Jul','08-Ago','09-Set','10-Out','11-Nov','12-Dez') AS mes,
  CONCAT(QUARTER(data_emissao), 'o tri')    AS trimestre,
  valor,
  primeiro_pagamento                        AS data_pagamento,
  DATEDIFF(primeiro_pagamento, data_emissao) AS dias_para_pagar,
  CASE
    WHEN DATEDIFF(primeiro_pagamento, data_emissao) <= 30 THEN '1. Ate 30 dias'
    WHEN DATEDIFF(primeiro_pagamento, data_emissao) <= 60 THEN '2. 31 a 60 dias'
    ELSE '3. Mais de 60 dias'
  END                                       AS faixa_prazo
FROM notas_unicas;

-- Conferência final: 35.980 notas e R$ 5.402.583.532,65
SELECT COUNT(*) AS linhas, SUM(valor) AS total
FROM vw_base_excel;
