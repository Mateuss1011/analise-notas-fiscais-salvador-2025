# Notas fiscais pagas pela Prefeitura de Salvador em 2025

Análise de dados públicos com **SQL (MariaDB)** e **Excel 2013**: da coleta no Portal da Transparência até um dashboard interativo pronto para um gestor.

**Pergunta do projeto:** para quem, quando e por quais secretarias foram pagas as notas fiscais da Prefeitura de Salvador em 2025?

![Dashboard](dashboard.png)

## Resultados

| Indicador | Valor |
|---|---|
| Total pago | R$ 5.402.583.532,65 |
| Notas fiscais | 35.980 |
| Valor médio por nota | R$ 150.155 (mediana: R$ 16.066) |
| Prazo médio de pagamento | 21 dias |

**Destaques de 2025**

- A **Saúde concentra 31,4%** do valor pago (R$ 1,70 bilhão em 11.728 notas).
- **Saúde, Educação e SEMOP somam 60%** do total.
- O maior fornecedor é a **CS Construções e Empreendimentos**, com R$ 275,6 milhões.
- **Março** foi o mês de maior valor (R$ 560,5 mi) e **janeiro**, o de menor (R$ 356,2 mi).
- **82% das notas foram pagas em até 30 dias.**
- **80% do valor** foi pago a fornecedores de Salvador.
- A **Educação quase dobrou em dezembro**: R$ 113,9 mi, contra uma média de R$ 64 mi nos outros meses.

## Etapas

1. **Coleta:** download do CSV na página [Notas Fiscais do Portal da Transparência de Salvador](https://transparencia.salvador.ba.gov.br/NotasFiscais), de 01/01 a 31/12/2025 (48.610 linhas).
2. **Importação:** a primeira tentativa, com tipos escolhidos automaticamente pelo Workbench, estragou os dados (fornecedor nulo, CNPJ e valores cortados). Refiz a importação com todas as colunas como texto e fiz a conversão em SQL.
3. **Limpeza:** conversão de datas (`STR_TO_DATE`) e valores no formato brasileiro (`REPLACE` + `CAST`), separação do código e do nome da secretaria e correção de acentos gravados com a codificação errada.
4. **Investigação de duplicidade:** das 48.610 linhas, **12.630 (26%) repetiam a mesma nota**, por mais de uma ordem bancária ou por duplicidade na base. Antes de remover, conferi se as repetições tinham sempre o mesmo valor: só 1 nota tinha valores diferentes. Resultado: 35.980 notas.
5. **Análise em SQL:** totais, evolução mensal, ranking de fornecedores, participação de cada secretaria (`SUM() OVER ()`) e variação mês a mês (`WITH` + `LAG`).
6. **View para o Excel:** a `vw_base_excel` entrega uma linha por nota, com mês, trimestre, prazo de pagamento e faixa de prazo já calculados, e com nome e CPF de pessoas físicas substituídos por "Pessoa física".
7. **Dashboard:** filtros por secretaria, trimestre, origem e período, que atualizam todos os indicadores e gráficos. O dashboard foi gerado com apoio de IA (Claude) a partir de um prompt detalhado e **conferido contra os resultados do SQL**; a aba Notas mostra a conferência.

## Decisões e limitações

- **Notas repetidas:** cada nota foi contada uma vez. Na única nota com dois valores (nº 19870), foi mantido o maior (R$ 19.000,00).
- **Filiais:** no Excel, fornecedores com mais de um CNPJ foram somados pelo nome. Por isso a Santa Casa de Misericórdia da Bahia aparece com R$ 243,9 mi (4 CNPJs), e não com R$ 154,2 mi como na consulta SQL por CNPJ.
- **Média x mediana:** a média de R$ 150 mil é puxada por poucas notas muito grandes; a mediana de R$ 16 mil mostra uma nota típica.
- **Período:** o portal só consulta um ano por vez, então notas emitidas em 2025 e pagas em 2026 podem não constar.
- **O que o valor representa:** o que cada fornecedor recebeu da Prefeitura, e não o faturamento total da empresa.
- **Privacidade:** nomes e CPFs de pessoas físicas não aparecem no relatório.

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `consultas_notas_salvador.sql` | Todo o SQL do projeto, comentado: importação, limpeza, duplicidade, análise e view |
| `Relatorio_notas_fiscais_Salvador_2025.xlsx` | Relatório no Excel: Dashboard, Tabelas, Notas e a base tratada |
| `dashboard.png` | Imagem do dashboard |

## Ferramentas

MariaDB 10.4 · MySQL Workbench · Excel 2013 · Conector ODBC

---

Feito por **Mateus Silva Santos**, Salvador - BA. Dados públicos do Portal da Transparência de Salvador.
