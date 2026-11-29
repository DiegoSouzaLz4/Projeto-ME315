-- e se o docente publicar mais um artigo nesta revista? (UNION ALL de uma linha hipotética)
SELECT a.titulo AS titulo, s.p AS p
FROM artigo_pontuacao s
INNER JOIN artigo a ON a.id_artigo = s.id_artigo
WHERE s.sessao = :sessao
UNION ALL
SELECT 'Novo artigo (simulado)', pmax
FROM revista_pmax
WHERE sourceid = :sourceid
ORDER BY p DESC
LIMIT 4
