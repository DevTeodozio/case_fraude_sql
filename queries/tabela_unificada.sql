--------------------------
-- PROJETO CASE DE FRAUDE
--------------------------


-- QUERY PRINCIPAL:
CREATE TABLE `unipds-aulas-sql.Capstone_Fraude.abt_fraude` AS (
SELECT
  # Contexto real da transação - retornando as colunas de entrega de documentos (indicativo inicial de fraude):
  trans.entrega_doc_1,
  trans.entrega_doc_2,
  trans.entrega_doc_3,

  # Indentifica também o comportamento da fraude com relação à data, valor, onde acontece, quais produtos e categorias mais afetadas:
  trans.data_compra,
  trans.valor_compra,
  trans.pais,
  trans.produto,
  trans.categoria_produto,

  # Informações sobre como o modelo está funcionando atualmente
  # Baseline - tudo o que for construído, tem que ser melhor do que o que já existe (em contexto de treinamento de modelos preditivos).
  # As colunas score_8, score_fraude_modelo e fraude são rótulos que identificam se a transação foi realmente uma fraude:
  s_mod.score_8,
  s_mod.score_fraude_modelo,
  s_mod.fraude,

  # Identifica o perfil de navegação e hábitos dos consumidores - scores comportamentais:
  s_comp.score_1,
  s_comp.score_2,
  s_comp.score_4,
  s_comp.score_5,
  s_comp.score_7,

  # Identifica o perfil de crédito e risco de cada transação - scores financeiros:
  s_fin.score_3,
  s_fin.score_6,
  s_fin.score_9,
  s_fin.score_10

FROM `unipds-aulas-sql.Capstone_Fraude.transacoes` AS trans
JOIN `unipds-aulas-sql.Capstone_Fraude.scores_comportamentais` AS s_comp -- aqui é INNER JOIN, mas podemos utilizar somente a palavra JOIN
    ON trans.id_transacao = s_comp.id_transacao
JOIN `unipds-aulas-sql.Capstone_Fraude.scores_financeiros` AS s_fin
    ON trans.id_transacao = s_fin.id_transacao
JOIN `unipds-aulas-sql.Capstone_Fraude.scores_modelo` AS s_mod
    ON trans.id_transacao = s_mod.id_transacao
WHERE trans.is_teste = 0 -- Remove as 200 linhas do Smoke Test (Teste de Fumaça - que verifica rapidamente se o modelo funciona)
)
;
