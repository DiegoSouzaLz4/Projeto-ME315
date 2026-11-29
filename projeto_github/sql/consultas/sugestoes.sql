-- revistas parecidas com as do docente: mesma categoria (self-join em revista_categoria)
-- afinidade = quantas vezes as categorias das revistas dele aparecem na revista sugerida
SELECT r.sourceid, r.titulo, pm.pmax AS percentil, COUNT(*) AS afinidade
FROM artigo a
INNER JOIN artigo_revista ar ON ar.id_artigo = a.id_artigo
INNER JOIN revista_categoria c1 ON c1.sourceid = ar.sourceid AND c1.ano = :ano
INNER JOIN revista_categoria c2 ON c2.categoria = c1.categoria AND c2.ano = :ano
INNER JOIN revista r ON r.sourceid = c2.sourceid
INNER JOIN revista_pmax pm ON pm.sourceid = r.sourceid
WHERE a.sessao = :sessao
  AND ROUND(pm.pmax, 6) >= :minimo
GROUP BY r.sourceid, r.titulo, pm.pmax
ORDER BY afinidade DESC, pm.pmax DESC, r.titulo
LIMIT :limite
