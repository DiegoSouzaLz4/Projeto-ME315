-- o mesmo, mas olhando o percentil dentro de UMA área
SELECT DISTINCT r.sourceid, r.titulo, ap.pmax AS percentil
FROM revista_area_pmax ap
INNER JOIN revista r ON r.sourceid = ap.sourceid
INNER JOIN revista_categoria c ON c.sourceid = ap.sourceid
WHERE ap.area = :area
  AND (c.categoria LIKE :termo OR r.titulo LIKE :termo)
  AND ROUND(ap.pmax, 6) >= :minimo
  AND ROUND(ap.pmax, 6) <= :maximo
ORDER BY ap.pmax DESC, r.titulo
LIMIT :limite
