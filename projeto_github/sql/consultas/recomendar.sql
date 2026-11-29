-- revistas de um tema (categoria ou título), em qualquer área, do maior p_i para o menor
SELECT DISTINCT r.sourceid, r.titulo, pm.pmax AS percentil
FROM revista_categoria c
INNER JOIN revista r ON r.sourceid = c.sourceid
INNER JOIN revista_pmax pm ON pm.sourceid = c.sourceid
WHERE (c.categoria LIKE :termo OR r.titulo LIKE :termo)
  AND ROUND(pm.pmax, 6) >= :minimo
  AND ROUND(pm.pmax, 6) <= :maximo
ORDER BY pm.pmax DESC, r.titulo
LIMIT :limite
