-- 4 melhores artigos em UMA área (bônus)
SELECT a.id_artigo, a.titulo, a.ano, a.periodico, x.p
FROM artigo_area x
INNER JOIN artigo a ON a.id_artigo = x.id_artigo
WHERE x.sessao = :sessao AND x.area = :area
ORDER BY x.p DESC, a.ano DESC, a.id_artigo
LIMIT 4
