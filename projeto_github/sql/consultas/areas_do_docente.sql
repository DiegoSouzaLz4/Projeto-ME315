-- áreas em que o docente tem artigo elegível
SELECT area, COUNT(*) AS artigos
FROM artigo_area
WHERE sessao = :sessao
GROUP BY area
ORDER BY artigos DESC, area
