-- artigos sem revista no SJR: todos os artigos EXCEPT os que têm revista
SELECT a.id_artigo, a.titulo, a.ano, a.periodico, a.issn
FROM artigo a
WHERE a.sessao = :sessao
EXCEPT
SELECT a.id_artigo, a.titulo, a.ano, a.periodico, a.issn
FROM artigo a
INNER JOIN artigo_revista ar ON ar.id_artigo = a.id_artigo
WHERE a.sessao = :sessao
ORDER BY 3 DESC
