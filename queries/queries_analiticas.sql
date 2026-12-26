--------------------------
-- PROJETO CASE DE FRAUDE
--------------------------

/* =====================================================================
   ANÁLISE DE FRAUDE EM TRANSAÇÕES — queries analíticas
   Base: abt_fraude (150.000 linhas × 20 colunas), grão = 1 transação
   Dialeto: BigQuery (GoogleSQL / Standard SQL)
   Notas de portabilidade ao final do arquivo.


   CONTEXTO DO CASE:
   
   O time de Liderança de Risco chega com um pedido em aberto:

    "Precisamos decidir onde investir no próximo trimestre:
    > Apertar regras?
    > Treinar um novo modelo?
    > Colocar revisão manual em algum segmento?
    
    Queremos que você, como Cientista de Dados, diga onde está o problema!"

   ===================================================================== */


   /* --------------------------------------------------------------------
   1. PANORAMA - tamanho do problema:

      Total de transações, nº de fraudes, taxa (%) e valor financeiro exposto.
      AVG(fraude) funciona como taxa porque fraude é 0/1.

      Antes de recortar por segmento, precisamos da linha de base:
      quão grande é o problema, em número e em dinheiro?
      Este panorama serve como régua de comparação de todos os resultados
      que norteiam a decisão e orientam se a situação está pior ou melhor
      do que a média geral.
      --------------------------------------------------------------------  
   */
SELECT
    COUNT(*)                                                                AS total,
    SUM(fraude)                                                             AS fraudes,
    ROUND(100.0*AVG(fraude), 3)                                             AS taxa_fraude_pct,
    ROUND(SUM(CASE WHEN fraude = 1 THEN valor_compra ELSE 0 END), 2)        AS valor_exposto,
    ROUND(AVG(CASE WHEN fraude = 1 THEN valor_compra END ), 2)              AS ticket_medio_fraude,
    ROUND(AVG(valor_compra), 2)                                             AS ticket_medio_geral

FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude`;




    /* --------------------------------------------------------------------
    2. ANÁLISE DE FRAUDE POR PAÍS (JOIN com dimensão + piso de volume).
       Primeiro recorte natural: o risco é o mesmo em todo o lugar ou tem geografia?
       O HAVING descarta praças pequenas demais para uma taxa confiável.
       --------------------------------------------------------------------
    */

/*
Obs.: 
   Utilizamos HAVING COUNT(*) >= 1000 para filtrar registros onde a contagem das transações é maior do que 1000 porque,
   supondo que temos um país com apenas 8 transações, por exemplo, e se dessas 8, temos 4 transações
   fraudulentas, isso daria uma taxa de 50%, o que acabaria liderando o ranking de países mais fraudulentos.
   Então, estaríamos destinando foco em um país com transação muito pequena e tomando decisões erradas.
   Portanto, o indicado é filtrar e focar a análise em países onde as transações ocorrem em maior volume.

   A nível de negócio, esse tipo de filtragem por país é importante porque, geralmente, regras anti-fraudes
   envolvem relações entre empresa e cliente. 
   Numa situação em que temos transações legítimas que foram barradas pelo modelo porque foram classificadas de forma
   incorreta, teremos atritos com o cliente, piorando o relacionamento e, consequentemente, gerando grandes prejuízos
   para a empresa.
   Se o risco está concentrado em um país específico, podemos "apertar as regras", de modo a evitar grandes perdas, e
   flexibilizar as regras em países onde o risco de fraude é bem mais baixo.
*/
SELECT
    p.nome_pais,
    p.regiao,
    COUNT(*)                        AS transacoes,
    ROUND(100.0*AVG(a.fraude), 2)   AS taxa_fraude_pct
FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude` AS abt_f
JOIN `unipds-aulas-sql.Capstone_Fraude.dim_paises` AS p
    ON p.sigla_pais = abt_f.pais
GROUP BY p.nome_pais, p.regiao
HAVING COUNT(*) >= 1000
ORDER BY taxa_fraude_pct DESC
;



    /* ----------------------------------------------------------------------
    3. RISCO CADASTRADO vs. REALIDADE (JOIN com dim_categorias)
       A empresa classificou as categorias como risco baixo, médio e alto.
       Antes de confiar nesta etiqueta para tomar decisão, precisamos testar
       se ela bate com a fraude observada.
    -------------------------------------------------------------------------
    */

/*
Obs.:
    Ao realizar a consulta, concluímos que as faixas percentuais estão muito próximas
    à média do Panorama Geral (taxa_fraude_pct = 5.0%).
    Além disso, as classificações de risco estão fora de ordem:
    Médio está maior do que Alto.
    Conclusão: 
    O nível de risco das categorias não está separando adequadamente o risco real de fraude.
    Assim, a recomendação inicial é não utilizar este classificador como regra para recalibrar
    um modelo de machine learning ou mesmo tomar decisões dentro da área de negócios, pois 
    esperava-se ver o risco Alto com a maior taxa de fraude e também uma maior diferença entre esses
    percentuais dentro de cada uma dessas classificações de risco.

*/
SELECT
    dim_cat.nivel_risco_categoria,
    COUNT(*)                            AS transacoes,
    ROUND(100 * AVG(abt_f.fraude), 2)   AS taxa_fraude_pct
FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude` AS abt_f
INNER JOIN `unipds-aulas-sql.Capstone_Fraude.dim_categorias` as dim_cat
    ON dim_cat.id_categoria = abt_f.categoria_produto
GROUP BY dim_cat.nivel_risco_categoria
ORDER BY taxa_fraude_pct DESC
;



    /* ----------------------------------------------------------------------
    4. FRAUDE POR FAIXA DE VALOR (CASE WHEN).
       Transforma o valor contínuo em faixas comparáveis.
       ----------------------------------------------------------------------
    */

/*
Obs.:
    Quando executamos a primeira query, foi verificado que o ticket médio
    das transações fraudulentas era maior do que o ticket médio das transações
    no modo geral. Isso levanta uma suspeita de que teremos maiores
    chance de ter fraude quando as transações forem mais caras.

    A query a seguir, classificará cada transação em diferentes grupos
    de acordo com o valor da compra.
*/
SELECT
    CASE
        WHEN valor_compra < 100 THEN '1) até R$ 100'
        WHEN valor_compra < 500 THEN '2) R$ 100 - R$ 500'
        ELSE                         '3) acima de R$ 500'
    END                              AS faixa_valor,
    COUNT(*)                         AS qtd_transacoes, -- contagem de transações em cada faixa de valor
    ROUND(100.0 * AVG(fraude), 2)    AS taxa_fraude_pct -- taxa de fraude por grupo       
FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude`
GROUP BY faixa_valor
ORDER BY faixa_valor
;


/*
    Temos um risco maior de fraude quando o valor das transações aumenta, mas será que estamos perdendo dinheiro nas transações
    acima de R$ 500,00 ou nas outras de valores mais baixos, por causa da discrepância na quantidade de transações?
    
    Para isso, iniciaremos uma query CTE que classificará registro a registro nas faixas de valores, retornando, 
    para cada faixa, a coluna fraude que mostrará se para aquela faixa houve ou não fraude real: (0 - não fraude, 1 - fraude),
    incluindo o valor da compra.
*/

-- Comparando taxa de fraude e onde está o dinheiro por faixa:
WITH base AS (
    SELECT
     CASE
        WHEN valor_compra < 100 THEN '1) até R$ 100'
        WHEN valor_compra < 500 THEN '2) R$ 100 - R$ 500'
        WHEN valor_compra >= 500 THEN '3) acima de R$ 500'
        ELSE                          '4) valor NULL' -- separa nulos em vez de escondê-los na faixa 3.
        END AS faixa_valor,
        fraude,
        valor_compra
    FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude`
)

SELECT
    faixa_valor,
    COUNT(*)                                                                            AS qtd_transacoes,
    SUM(fraude)                                                                         AS fraudes,
    ROUND(100.0 * SUM(fraude) / COUNT(*), 2)                                            AS taxa_fraude_pct,
    ROUND(100.0 * SUM(fraude) / SUM(SUM(fraude)) OVER (), 1)                            AS pct_dos_casos, -- % das fraudes daquela faixa sobre o valor total de fraudes.
    ROUND(SUM(CASE WHEN fraude = 1 THEN valor_compra ELSE 0 END), 2)                    AS valor_exposto, -- mostra a perda monetária em cada grupo
    ROUND(100.0 * SUM(CASE WHEN fraude = 1 THEN valor_compra ELSE 0 END)
         / SUM(SUM(CASE WHEN fraude = 1 THEN valor_compra ELSE 0 END)) OVER (), 1)      AS pct_do_valor,
    ROUND(SAFE_DIVIDE(
            SUM(CASE WHEN fraude = 1 THEN valor_compra ELSE 0 END),
            SUM(fraude)
    ), 2)                                                                               AS perda_media_por_fraude

FROM base
GROUP BY faixa_valor
ORDER BY faixa_valor
;



    /* ----------------------------------------------------------------------
    5. O ESCORE DO MODELO SEPARA FRAUDE? (NTILE - função de janela)
       Divide a base em 10 faixar iguais por score e mede a taxa em cada uma.
       Espera-se que a taxa cresça de forma consistente do decil 1 ao 10.
       ----------------------------------------------------------------------
    */
WITH faixas AS (
    SELECT
    fraude,
    NTILE(10) OVER (ORDER BY score_fraude_modelo) AS decil
    FROM `unipds-aulas-sql.Capstone_Fraude.abt_fraude`
)
SELECT
    decil,
    COUNT(*)                            AS transacoes,
    ROUND(100.0 * AVG(fraude), 2)       taxa_fraude_pct 
FROM faixas
GROUP BY decil
ORDER BY decil
;











