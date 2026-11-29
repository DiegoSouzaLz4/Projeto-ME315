-- 03_percentis.sql: percentil dentro de cada área e ano (aulas 6 e 9: LEFT JOIN, COUNT, GROUP BY)
-- Maior SJR = 1, menor = 0. Percentil = 1 - (revistas com SJR maior) / (n - 1).
-- Revistas empatadas ficam com o mesmo valor. Revista sem SJR (guardada como 0) vale 0.
INSERT INTO ranking (area, ano, sourceid, sjr, percentil)
SELECT r1.area, r1.ano, r1.sourceid, r1.sjr,
       CASE WHEN r1.sjr = 0 THEN 0
            WHEN n.n = 1 THEN 1
            ELSE 1 - COUNT(r2.sourceid) * 1.0 / (n.n - 1)
       END
FROM ranking_cru r1
LEFT JOIN ranking_cru r2
       ON r2.area = r1.area AND r2.ano = r1.ano AND r2.sjr > r1.sjr
INNER JOIN area_ano_n n
       ON n.area = r1.area AND n.ano = r1.ano
GROUP BY r1.area, r1.ano, r1.sourceid, r1.sjr, n.n;

-- melhor percentil da revista em cada área (entre os anos)
INSERT INTO revista_area_pmax (sourceid, area, pmax)
SELECT sourceid, area, MAX(percentil)
FROM ranking
GROUP BY sourceid, area;

-- melhor percentil da revista em qualquer área e ano: é o p_i do artigo
INSERT INTO revista_pmax (sourceid, pmax)
SELECT sourceid, MAX(pmax)
FROM revista_area_pmax
GROUP BY sourceid;

DROP TABLE IF EXISTS ranking_cru;
DROP TABLE IF EXISTS categoria_cru;
DROP TABLE IF EXISTS issn_cru;
DROP TABLE IF EXISTS revista_cru;
