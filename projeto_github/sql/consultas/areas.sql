-- áreas disponíveis no banco (para os menus)
SELECT area, COUNT(*) AS revistas
FROM revista_area_pmax
GROUP BY area
ORDER BY area
