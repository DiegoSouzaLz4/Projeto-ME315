SELECT sourceid, titulo
FROM revista
WHERE titulo_norm LIKE :termo
ORDER BY titulo
LIMIT 30
