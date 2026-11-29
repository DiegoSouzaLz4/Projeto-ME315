-- 02_carga.sql: das tabelas cruas para as tabelas finais (aula 8: INSERT INTO ... SELECT)
INSERT INTO revista (sourceid, titulo, titulo_norm)
SELECT sourceid, titulo, titulo_norm
FROM revista_cru;

-- o mesmo ISSN pode aparecer em várias áreas e anos: DISTINCT deixa um só
INSERT INTO revista_issn (issn, sourceid)
SELECT DISTINCT issn, sourceid
FROM issn_cru;

INSERT INTO revista_categoria (sourceid, ano, categoria, quartil)
SELECT DISTINCT sourceid, ano, categoria, quartil
FROM categoria_cru;

-- n = número de revistas de cada área e ano (inclui as sem SJR)
INSERT INTO area_ano_n (area, ano, n)
SELECT area, ano, COUNT(*)
FROM ranking_cru
GROUP BY area, ano;
