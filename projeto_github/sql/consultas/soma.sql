-- pontuação de um conjunto de artigos (o /*IDS*/ vira a lista de ids escolhidos)
SELECT SUM(p) AS pontuacao, COUNT(*) AS artigos
FROM artigo_pontuacao
WHERE sessao = :sessao
  AND id_artigo IN (/*IDS*/)
