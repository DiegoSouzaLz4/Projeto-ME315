-- p_i de cada artigo do período, só com revistas de p_i >= :minimo (0,25)
-- ROUND evita que 0,25 calculado como 0,2499999 seja cortado por erro de decimais
DELETE FROM artigo_area WHERE sessao = :sessao;
DELETE FROM artigo_pontuacao WHERE sessao = :sessao;

INSERT INTO artigo_pontuacao (sessao, id_artigo, p)
SELECT a.sessao, a.id_artigo, MAX(pm.pmax)
FROM artigo a
INNER JOIN artigo_revista ar ON ar.id_artigo = a.id_artigo
INNER JOIN revista_pmax pm ON pm.sourceid = ar.sourceid
WHERE a.sessao = :sessao
  AND a.ano BETWEEN :ini AND :fim
  AND ROUND(pm.pmax, 6) >= :minimo
GROUP BY a.sessao, a.id_artigo;

-- o mesmo, área por área (bônus)
INSERT INTO artigo_area (sessao, id_artigo, area, p)
SELECT a.sessao, a.id_artigo, ap.area, MAX(ap.pmax)
FROM artigo a
INNER JOIN artigo_revista ar ON ar.id_artigo = a.id_artigo
INNER JOIN revista_area_pmax ap ON ap.sourceid = ar.sourceid
WHERE a.sessao = :sessao
  AND a.ano BETWEEN :ini AND :fim
  AND ROUND(ap.pmax, 6) >= :minimo
GROUP BY a.sessao, a.id_artigo, ap.area;
