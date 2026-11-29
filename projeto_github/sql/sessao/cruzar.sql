-- qual revista do SJR é cada artigo: primeiro pelo ISSN, depois pelo nome
INSERT INTO artigo_revista (sessao, id_artigo, sourceid, via)
SELECT a.sessao, a.id_artigo, ri.sourceid, 'ISSN'
FROM artigo a
INNER JOIN revista_issn ri ON ri.issn = a.issn
WHERE a.sessao = :sessao;

-- artigos que o ISSN não resolveu (EXCEPT, aula 12)
INSERT INTO artigo_pendente (sessao, id_artigo)
SELECT sessao, id_artigo FROM artigo WHERE sessao = :sessao
EXCEPT
SELECT sessao, id_artigo FROM artigo_revista WHERE sessao = :sessao;

-- para esses, tenta o título da revista normalizado
INSERT INTO artigo_revista (sessao, id_artigo, sourceid, via)
SELECT a.sessao, a.id_artigo, r.sourceid, 'NOME'
FROM artigo_pendente p
INNER JOIN artigo a ON a.id_artigo = p.id_artigo
INNER JOIN revista r ON r.titulo_norm = a.periodico_norm
WHERE p.sessao = :sessao;
