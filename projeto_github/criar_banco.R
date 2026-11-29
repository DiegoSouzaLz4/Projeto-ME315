# Roda uma vez: lê as planilhas do SJR (dados/sjr/) e monta banco/credenciamento.sqlite
# Uso: Rscript criar_banco.R [pasta_sjr] [arquivo_do_banco]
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

pasta <- if (length(args) >= 1) args[1] else "dados/sjr"
banco <- if (length(args) >= 2) args[2] else "banco/credenciamento.sqlite"

# Monta num arquivo temporário e só troca o banco antigo se tudo der certo
# (assim um erro, como pasta errada, não apaga o banco que já funciona).
final <- banco
banco <- paste0(final, ".novo")
if (file.exists(banco)) file.remove(banco)
con <- conectar(banco)
inicio <- Sys.time()

ok <- tryCatch({
cat("1) esquema\n");              rodar_sql(con, "sql/01_esquema.sql")
cat("2) lendo as planilhas...\n"); sjr <- ler_sjr(pasta); gravar_sjr(con, sjr)
cat("3) carga\n");                rodar_sql(con, "sql/02_carga.sql")
cat("4) percentis (SQL)...\n");   rodar_sql(con, "sql/03_percentis.sql")

print(dbGetQuery(con, "SELECT (SELECT COUNT(*) FROM revista) AS revistas,
                              (SELECT COUNT(*) FROM revista_issn) AS issns,
                              (SELECT COUNT(*) FROM ranking) AS linhas_ranking"))
  TRUE
}, error = function(e) {
  dbDisconnect(con); file.remove(banco)   # não deixa lixo; o banco antigo continua intacto
  stop(conditionMessage(e), call. = FALSE)
})
invisible(dbExecute(con, "VACUUM"))   # só encolhe o arquivo depois do DROP das tabelas cruas
dbDisconnect(con)
file.copy(banco, final, overwrite = TRUE); file.remove(banco)
cat(sprintf("Pronto em %.0f s: %s\n", as.numeric(difftime(Sys.time(), inicio, units = "secs")), final))
