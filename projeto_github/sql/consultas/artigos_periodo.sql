-- todos os artigos do currículo e o que aconteceu com cada um (LEFT JOIN + CASE WHEN)
SELECT a.id_artigo, a.titulo, a.ano, a.periodico,
       MAX(ar.via) AS encontrado_por,
       MAX(pm.pmax) AS p_revista,
       CASE WHEN a.ano < :ini OR a.ano > :fim THEN 'fora do período'
            WHEN MAX(s.p) >= 0 THEN 'elegível'
            WHEN MAX(pm.pmax) >= 0 THEN 'abaixo de 0,25'
            ELSE 'revista não encontrada no SJR'
       END AS situacao
FROM artigo a
LEFT JOIN artigo_revista ar ON ar.id_artigo = a.id_artigo
LEFT JOIN revista_pmax pm ON pm.sourceid = ar.sourceid
LEFT JOIN artigo_pontuacao s ON s.id_artigo = a.id_artigo
WHERE a.sessao = :sessao
GROUP BY a.id_artigo, a.titulo, a.ano, a.periodico
ORDER BY a.ano DESC, a.titulo
