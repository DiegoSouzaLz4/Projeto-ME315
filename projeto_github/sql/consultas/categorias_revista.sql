SELECT categoria, quartil
FROM revista_categoria
WHERE sourceid = :sourceid AND ano = :ano
ORDER BY categoria
