-- artigos elegíveis, do maior p_i para o menor (LIMIT 4 = os 4 melhores)
SELECT a.id_artigo, a.titulo, a.ano, a.periodico, s.p
FROM artigo_pontuacao s
INNER JOIN artigo a ON a.id_artigo = s.id_artigo
WHERE s.sessao = :sessao
ORDER BY s.p DESC, a.ano DESC, a.id_artigo
LIMIT :limite
