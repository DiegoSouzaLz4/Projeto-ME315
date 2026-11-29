# Confere o SQL contra um cálculo independente em R.
# Uso (na pasta do projeto):  Rscript testes/testar.R [pasta_sjr]
# Usa um banco separado (banco/teste.sqlite); não mexe no principal.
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
if (!file.exists("R/banco.R")) stop("Pasta errada: o R está em ", getwd(), ". Use setwd() para a pasta do projeto (a que tem app.R e a pasta R/) e rode de novo.")
for (f in list.files("R", full.names = TRUE)) source(f, encoding = "UTF-8")

pasta_sjr <- if (length(args)) args[1] else "dados/sjr"
falhas <- 0
ok <- function(cond, msg) {
  cat(if (isTRUE(cond)) "  [OK]     " else "  [FALHOU] ", msg, "\n", sep = "")
  if (!isTRUE(cond)) falhas <<- falhas + 1
}

caminho <- "banco/teste.sqlite"
if (file.exists(caminho)) file.remove(caminho)
con <- conectar(caminho)
rodar_sql(con, "sql/01_esquema.sql")
sjr <- ler_sjr(pasta_sjr)
gravar_sjr(con, sjr)
rodar_sql(con, "sql/02_carga.sql")
rodar_sql(con, "sql/03_percentis.sql")

# -----------------------------------------------------------------------------
cat("\nTESTE 1 - SQL só usa o que foi visto em aula\n")
proibido <- c("\\bWITH\\b", "\\bOVER\\s*\\(", "\\bVIEW\\b", "GROUP_CONCAT", "COALESCE", "IFNULL", "NULLIF",
              "INSERT\\s+OR", "\\bGLOB\\b", "\\bIS\\s+(NOT\\s+)?NULL\\b", "CREATE\\s+(UNIQUE\\s+)?INDEX",
              "ROW_NUMBER", "PERCENT_RANK", "\\bRANK\\s*\\(", "\\(\\s*SELECT\\b", "AUTOINCREMENT", "\\bATTACH\\b")
for (arq in list.files("sql", pattern = "\\.sql$", recursive = TRUE, full.names = TRUE)) {
  sql <- paste(grep("^\\s*--", readLines(arq, warn = FALSE), value = TRUE, invert = TRUE), collapse = "\n")
  achou <- proibido[vapply(proibido, grepl, logical(1), x = sql, ignore.case = TRUE)]
  ok(length(achou) == 0, paste0(arq, if (length(achou)) paste(" usa:", paste(achou, collapse = ", ")) else ""))
}

# -----------------------------------------------------------------------------
cat("\nTESTE 2 - percentil do SQL = percentil calculado em R, direto dos CSVs\n")
base <- sjr$ranking
base$sourceid <- as.numeric(base$sourceid)   # número, para o merge não depender de texto ("1e+05")
base$p <- NA_real_
for (g in split(seq_len(nrow(base)), paste(base$area, base$ano))) {
  n <- length(g)
  pos <- rank(-base$sjr[g], ties.method = "min")          # 1 = maior SJR
  base$p[g] <- if (n > 1) 1 - (pos - 1) / (n - 1) else 1
  base$p[g][base$sjr[g] == 0] <- 0                        # sem SJR vale 0
}
obtido <- dbGetQuery(con, "SELECT area, ano, sourceid, percentil FROM ranking")
obtido$sourceid <- as.numeric(obtido$sourceid)
cmp <- merge(base, obtido, by = c("area", "ano", "sourceid"))
ok(nrow(cmp) == nrow(base) && nrow(obtido) == nrow(base), sprintf("%d linhas de ranking, todas com percentil", nrow(base)))
ok(max(abs(cmp$p - cmp$percentil)) < 1e-9, "diferença máxima entre R e SQL < 1e-9")
ok(all(obtido$percentil >= 0 & obtido$percentil <= 1), "percentis entre 0 e 1")
ok(dbGetQuery(con, "SELECT COUNT(*) AS n FROM ranking WHERE sjr = 0 AND percentil <> 0")$n == 0, "revista sem SJR vale 0")
ok(dbGetQuery(con, "SELECT COUNT(*) AS n FROM ranking r WHERE r.percentil = 1 AND r.sjr = 0")$n == 0, "ninguém com SJR 0 vale 1")
ok(dbGetQuery(con, "SELECT COUNT(*) AS n FROM revista_issn WHERE LENGTH(issn) <> 8")$n == 0, "todo ISSN do SJR tem 8 caracteres")
esperado <- aggregate(p ~ sourceid, data = base, FUN = max)
pm <- dbGetQuery(con, "SELECT sourceid, pmax FROM revista_pmax")
pm$sourceid <- as.numeric(pm$sourceid)
cmp2 <- merge(esperado, pm, by = "sourceid")
ok(nrow(cmp2) == nrow(esperado) && max(abs(cmp2$p - cmp2$pmax)) < 1e-9, "p_i da revista = máximo entre áreas e anos")

# -----------------------------------------------------------------------------
cat("\nTESTE 3 - período com licenças em cascata\n")
per <- function(...) unname(calcular_periodo(...)[["ini"]])
lic <- function(tipo, ano = NA, meses = 0) data.frame(tipo = tipo, ano = ano, meses = meses)
ok(per(2026) == 2023, "sem licença: 2023 a 2026 (4 anos)")
ok(per(2026, lic("parental", 2024)) == 2021, "parental em 2024: 2021 a 2026 (6 anos)")
ok(per(2026, lic("parental", 2015)) == 2023, "parental antiga (fora do período): não muda")
ok(per(2026, lic("pcd")) == 2022, "PcD: 5 anos")
ok(per(2026, rbind(lic("pcd"), lic("parental", 2025))) == 2021, "PcD + parental: vale o maior (6 anos)")
ok(per(2026, lic("medica", 2025, 14)) == 2021, "médica de 14 meses: +2 anos")
exemplo <- rbind(lic("parental", 2024), lic("medica", 2021, 12), lic("parental", 2020))
ok(per(2026, exemplo) == 2018, "exemplo do professor: parental 2024 -> médica 2021 -> parental 2020 = 2018")

# -----------------------------------------------------------------------------
cat("\nTESTE 4 - currículo sintético com resposta conhecida\n")
issn_de <- dbGetQuery(con, "SELECT sourceid, MIN(issn) AS issn FROM revista_issn GROUP BY sourceid")
tit_de  <- dbGetQuery(con, "SELECT sourceid, titulo FROM revista")
issn_de$sourceid <- as.numeric(issn_de$sourceid); tit_de$sourceid <- as.numeric(tit_de$sourceid)
info <- merge(merge(esperado, issn_de), tit_de)
usadas <- c()
escolhe <- function(alvo, filtro = rep(TRUE, nrow(info))) {
  cand <- info[filtro & !info$sourceid %in% usadas, ]
  r <- cand[which.min(abs(cand$p - alvo)), ]
  usadas <<- c(usadas, r$sourceid)
  r
}
j1 <- escolhe(0.45)
j2 <- escolhe(0.35, !grepl("[^A-Za-z ]", info$titulo) & !duplicated(info$titulo))
j3 <- escolhe(0.30, substr(info$issn, 1, 1) == "0")
j4 <- escolhe(0.10); j5 <- escolhe(0.40); j6 <- escolhe(0.20)
hifen <- function(x) paste0(substr(x, 1, 4), "-", substr(x, 5, 8))

artigos <- data.frame(
  titulo    = c("Estudo de catálise em reatores", "Modelagem de processos", "ESTUDO DE CATALISE EM REATORES.",
                "Separação por membranas", "Artigo em revista fraca", "Artigo antigo",
                "Artigo abaixo do corte", "Artigo em revista fora do SJR"),
  ano       = c(2024, 2023, 2024, 2026, 2025, 2021, 2025, 2024),
  periodico = c(j1$titulo, toupper(j2$titulo), j1$titulo, j3$titulo, j4$titulo, j5$titulo, j6$titulo, "Revista Inexistente"),
  issn      = c(hifen(j1$issn), "", tolower(j1$issn), sub("^0", "", j3$issn), j4$issn, j5$issn, j6$issn, "12345678"),
  stringsAsFactors = FALSE)

doc <- xml_new_root("CURRICULO-VITAE", "NUMERO-IDENTIFICADOR" = "0000000000000001")
xml_add_child(doc, "DADOS-GERAIS", "NOME-COMPLETO" = "Docente Sintético")
prod <- xml_add_child(xml_add_child(doc, "PRODUCAO-BIBLIOGRAFICA"), "ARTIGOS-PUBLICADOS")
for (i in seq_len(nrow(artigos))) {
  a <- xml_add_child(prod, "ARTIGO-PUBLICADO")
  xml_add_child(a, "DADOS-BASICOS-DO-ARTIGO", "TITULO-DO-ARTIGO" = artigos$titulo[i], "ANO-DO-ARTIGO" = artigos$ano[i], "DOI" = "")
  xml_add_child(a, "DETALHAMENTO-DO-ARTIGO", "TITULO-DO-PERIODICO-OU-REVISTA" = artigos$periodico[i], "ISSN" = artigos$issn[i])
}
arq <- file.path(tempdir(), "cv_sintetico.xml")
write_xml(doc, arq, encoding = "ISO-8859-1")
cv <- ler_lattes(arq)

ok(sum(cv$artigos$duplicado) == 1, "uma duplicata marcada (título com caixa, acento e ponto diferentes)")
S <- "teste-1"
carregar_curriculo(con, S, cv)
r <- avaliar(con, S, 2026)
esp <- j1$p + j2$p + j3$p
ok(abs(r$pontuacao - esp) < 1e-9, sprintf("sem licença: %.4f (esperado %.4f)", r$pontuacao, esp))
ok(!r$credenciado, "sem licença: não credenciado")
sit <- setNames(r$artigos$situacao, r$artigos$titulo)
ok(sit[["Modelagem de processos"]] == "elegível", "artigo sem ISSN achado pelo nome da revista")
ok(r$artigos$encontrado_por[r$artigos$titulo == "Modelagem de processos"] == "NOME", "... via NOME")
ok(sit[["Separação por membranas"]] == "elegível", "ISSN sem zero à esquerda e artigo do ano do pedido (2026)")
ok(sit[["Artigo em revista fraca"]] == "abaixo de 0,25", "revista com p < 0,25 não conta")
ok(sit[["Artigo em revista fora do SJR"]] == "revista não encontrada no SJR", "revista fora do SJR sinalizada")
ok(sit[["Artigo antigo"]] == "fora do período", "artigo de 2021 fora do período padrão")
ok(nrow(r$nao_encontrados) == 1 && r$nao_encontrados$titulo == "Artigo em revista fora do SJR", "EXCEPT lista só o não encontrado")

r2 <- avaliar(con, S, 2026, lic("parental", 2025))
esp2 <- j1$p + j5$p + j2$p + j3$p
ok(r2$periodo[["ini"]] == 2021, "licença parental em 2025: período começa em 2021")
ok(abs(r2$pontuacao - esp2) < 1e-9, sprintf("com licença: %.4f (esperado %.4f)", r2$pontuacao, esp2))
ok(r2$credenciado && nrow(r2$top4) == 4, "com licença: credenciado, com 4 artigos")
ok(abs(somar(con, S, r2$top4$id_artigo[1:2]) - (j1$p + j5$p)) < 1e-9, "troca manual: soma de dois artigos escolhidos")
ok(somar(con, S, integer(0)) == 0, "nenhum artigo escolhido: soma 0")

pa <- pontuacao_por_area(con, S)
ok(nrow(pa) >= 1 && all(pa$pontuacao <= r2$pontuacao + 1e-9), "bônus por área: nunca acima da pontuação geral")
sim <- consultar(con, "sql/consultas/simular.sql", list(sessao = S, sourceid = j1$sourceid))
ok(nrow(sim) == 4 && "Novo artigo (simulado)" %in% sim$titulo, "simulação inclui o artigo novo")

rec <- consultar(con, "sql/consultas/recomendar.sql", list(termo = "%catal%", minimo = 0.5, maximo = 1, limite = 5))
ok(nrow(rec) > 0 && all(rec$percentil >= 0.5) && !is.unsorted(rev(rec$percentil)), "recomendador: filtra e ordena")
sug <- consultar(con, "sql/consultas/sugestoes.sql", list(sessao = S, ano = 2025, minimo = 0.25, limite = 5))
ok(nrow(sug) > 0, "sugestões a partir do currículo")

carregar_curriculo(con, "teste-2", cv)
rodar_sql(con, "sql/sessao/limpar.sql", list(sessao = S))
ok(dbGetQuery(con, "SELECT COUNT(*) AS n FROM artigo WHERE sessao = 'teste-1'")$n == 0, "limpar apaga a sessão")
ok(dbGetQuery(con, "SELECT COUNT(*) AS n FROM artigo WHERE sessao = 'teste-2'")$n > 0, "... sem mexer nas outras")
rodar_sql(con, "sql/sessao/limpar.sql", list(sessao = "teste-2"))

# -----------------------------------------------------------------------------
cat("\nTESTE 5 - currículos reais (estrutura e robustez)\n")
for (f in list.files("dados/lattes", pattern = "\\.(zip|xml)$", full.names = TRUE)) {
  cv <- ler_lattes(f)
  a <- cv$artigos
  ok(nrow(a) > 0, sprintf("%s: %d artigos, %d duplicatas", basename(f), nrow(a), sum(a$duplicado)))
  ok(all(is.na(a$issn) | nchar(a$issn) == 8), "  ISSNs com 8 caracteres")
  ok(!any(grepl("Ã|�", a$titulo)), "  acentos sem lixo de codificação")
  s <- paste0("real-", basename(f))
  carregar_curriculo(con, s, cv)
  ano <- if (max(a$ano, na.rm = TRUE) >= 2025) 2026 else 2021
  r <- avaliar(con, s, ano)
  cat(sprintf("     pedido em %d: %d artigos no período, %d elegíveis (só Chemical Engineering), pontuação %.3f\n",
              ano, sum(r$artigos$situacao != "fora do período"), nrow(r$elegiveis), r$pontuacao))
  rodar_sql(con, "sql/sessao/limpar.sql", list(sessao = s))
}

dbDisconnect(con)
cat(sprintf("\n%s\n", if (falhas == 0) "TODOS OS TESTES PASSARAM" else paste(falhas, "TESTE(S) FALHARAM")))
quit(status = as.integer(falhas > 0))
