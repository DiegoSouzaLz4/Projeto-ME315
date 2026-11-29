-- percentil da revista em cada área e ano
SELECT area, ano, sjr, percentil
FROM ranking
WHERE sourceid = :sourceid
ORDER BY area, ano
