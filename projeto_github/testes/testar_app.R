# Testa o servidor do site sem abrir o navegador (shiny::testServer).
# Uso: Rscript testes/testar_app.R   (precisa do banco/credenciamento.sqlite)
# Entra na pasta do projeto, de onde quer que o script seja chamado
args <- commandArgs(trailingOnly = TRUE)
args <- ifelse(grepl("^(/|[A-Za-z]:|\\\\)", args), args, file.path(getwd(), args))   # caminhos valem a partir de onde o usuário estava
local({
  f <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1])))
    if (basename(d) == "testes") d <- dirname(d)
    setwd(d)
  }
})
Sys.setenv(APP_SENHA = "abc123")
app <- source("app.R", encoding = "UTF-8")$value
falhas <- 0
ok <- function(cond, msg) { cat(if (isTRUE(cond)) "  [OK]     " else "  [FALHOU] ", msg, "\n", sep = ""); if (!isTRUE(cond)) falhas <<- falhas + 1 }

# currículo sintético com 4 revistas de percentis conhecidos
con <- conectar()
rev <- dbGetQuery(con, "SELECT r.titulo, i.issn, pm.pmax FROM revista_pmax pm
                        INNER JOIN revista r ON r.sourceid = pm.sourceid
                        INNER JOIN revista_issn i ON i.sourceid = pm.sourceid
                        WHERE pm.pmax >= 0.5 ORDER BY pm.pmax DESC LIMIT 6")
dbDisconnect(con)
doc <- xml_new_root("CURRICULO-VITAE", "NUMERO-IDENTIFICADOR" = "1")
xml_add_child(doc, "DADOS-GERAIS", "NOME-COMPLETO" = "Docente do Teste")
prod <- xml_add_child(xml_add_child(doc, "PRODUCAO-BIBLIOGRAFICA"), "ARTIGOS-PUBLICADOS")
for (i in 1:6) {
  a <- xml_add_child(prod, "ARTIGO-PUBLICADO")
  xml_add_child(a, "DADOS-BASICOS-DO-ARTIGO", "TITULO-DO-ARTIGO" = paste("Artigo", i), "ANO-DO-ARTIGO" = 2023 + (i %% 3), "DOI" = "")
  xml_add_child(a, "DETALHAMENTO-DO-ARTIGO", "TITULO-DO-PERIODICO-OU-REVISTA" = rev$titulo[i], "ISSN" = rev$issn[i])
}
arq <- file.path(tempdir(), "cv.xml"); write_xml(doc, arq, encoding = "ISO-8859-1")

testServer(app, {
  session$setInputs(senha = "errada", entrar = 1); ok(!logado(), "senha errada não entra")
  session$setInputs(senha = "abc123", entrar = 2); ok(logado(), "senha certa entra")
  ok(!is.null(output$tela), "tela principal desenhada")

  session$setInputs(lattes = data.frame(name = "cv.xml", size = 1, type = "text/xml", datapath = arq))
  ok(!is.null(cv()) && nrow(cv()$artigos) == 6, "currículo lido (6 artigos)")

  session$setInputs(lic_tipo = "parental", lic_ano = 2025, lic_meses = 0, lic_add = 1)
  ok(nrow(licencas()) == 1, "licença adicionada")
  session$setInputs(ano_pedido = 2026, calcular = 1)
  r <- res()
  ok(r$periodo[["ini"]] == 2021 && r$periodo[["fim"]] == 2026, "período com licença parental: 2021 a 2026")
  ok(nrow(r$top4) == 4 && r$credenciado, sprintf("4 melhores, soma %.3f, credenciado", r$pontuacao))
  ok(abs(soma() - r$pontuacao) < 1e-9, "soma da seleção padrão = pontuação")
  ok(!is.null(output$resultado), "resultado desenhado")

  session$setInputs(troca = as.character(r$elegiveis$id_artigo[5:6]))
  ok(abs(soma() - sum(r$elegiveis$p[5:6])) < 1e-9, "trocar artigos recalcula a soma")
  ok(soma() < r$pontuacao, "trocar por piores artigos reduz a pontuação")
  session$setInputs(troca = as.character(r$elegiveis$id_artigo[1:6]))
  ok(length(escolhidos()) == 4, "mais de 4 marcados: só 4 entram")

  # segunda rodada: mudar a licença e calcular de novo precisa mudar tudo (bug da seleção antiga)
  session$setInputs(lic_limpar = 1); ok(nrow(licencas()) == 0, "licenças limpas")
  session$setInputs(ano_pedido = 2026, calcular = 2)
  ok(r$periodo[["ini"]] == 2021 && res()$periodo[["ini"]] == 2023, "recalcular sem licença: período volta a 2023")
  ok(identical(as.integer(escolhidos()), as.integer(res()$top4$id_artigo)), "recalcular reinicia a seleção nos novos 4 melhores")
  ok(abs(soma() - res()$pontuacao) < 1e-9, "soma acompanha o novo cálculo")

  # percentil: faixas diferentes dão listas diferentes e dentro da faixa
  session$setInputs(termo = "a", area_busca = "Todas as áreas", faixa = c(0.25, 0.4), limite = 20, buscar = 1)
  baixo <- revistas()$dados
  ok(nrow(baixo) > 0 && all(baixo$percentil >= 0.25 & baixo$percentil <= 0.4 + 1e-6), "faixa 0,25-0,40 só traz revistas nessa faixa")
  session$setInputs(faixa = c(0.9, 1), buscar = 2)
  ok(min(revistas()$dados$percentil) >= 0.9 && !identical(baixo$sourceid, revistas()$dados$sourceid), "mudar a faixa e buscar de novo atualiza a lista")
  session$setInputs(termo = "a", area_busca = "Todas as áreas", faixa = c(0.5, 1), limite = 20, buscar = 3)
  ok(nrow(revistas()$dados) > 0 && "Categorias" %in% names(revistas()$dados), "busca de revistas com categorias")
  session$setInputs(sugerir = 1)
  ok(grepl("parecidas", revistas()$titulo) && nrow(revistas()$dados) > 0, "sugestões pelo Lattes")

  session$setInputs(q_revista = rev$titulo[1], q_buscar = 1)
  ok(nrow(achadas()) >= 1, "busca de revista por nome")
  session$setInputs(q_revista_id = achadas()$sourceid[1], simular = 1)
  ok(!is.null(output$revista_detalhe) && !is.null(output$simulacao), "detalhe e simulação desenhados")
})
cat(sprintf("\n%s\n", if (falhas == 0) "SITE OK" else paste(falhas, "FALHA(S)")))
quit(status = as.integer(falhas > 0))
