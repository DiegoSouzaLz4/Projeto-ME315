-- apaga tudo o que a sessão enviou (filhos primeiro)
DELETE FROM artigo_area WHERE sessao = :sessao;
DELETE FROM artigo_pontuacao WHERE sessao = :sessao;
DELETE FROM artigo_pendente WHERE sessao = :sessao;
DELETE FROM artigo_revista WHERE sessao = :sessao;
DELETE FROM artigo WHERE sessao = :sessao;
