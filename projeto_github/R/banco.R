# Conexão com o banco e execução de arquivos .sql
suppressPackageStartupMessages({
  library(DBI)
  library(RSQLite)
})

conectar <- function(caminho = Sys.getenv("DB_PATH", "banco/credenciamento.sqlite")) {
  dir.create(dirname(caminho), showWarnings = FALSE, recursive = TRUE)
  con <- dbConnect(SQLite(), caminho)
  dbExecute(con, "PRAGMA foreign_keys = ON")
  con
}

# Roda um arquivo com vários comandos. Cada comando termina com ";" no fim da linha.
# `params` (lista nomeada) só é passado aos comandos que usam o parâmetro (:nome).
rodar_sql <- function(con, arquivo, params = NULL) {
  linhas <- readLines(arquivo, encoding = "UTF-8", warn = FALSE)
  linhas <- linhas[!grepl("^\\s*--", linhas)]
  comandos <- trimws(strsplit(paste(linhas, collapse = "\n"), ";\\s*(\n|$)")[[1]])
  for (cmd in comandos[comandos != ""]) {
    usados <- names(params)[vapply(names(params), function(n) grepl(paste0(":", n, "\\b"), cmd), logical(1))]
    dbExecute(con, cmd, params = if (length(usados)) params[usados] else NULL)
  }
  invisible(TRUE)
}

# Roda uma consulta (um comando por arquivo). `ids` troca /*IDS*/ por uma lista de números.
consultar <- function(con, arquivo, params = NULL, ids = NULL) {
  linhas <- readLines(arquivo, encoding = "UTF-8", warn = FALSE)
  sql <- paste(linhas[!grepl("^\\s*--", linhas)], collapse = "\n")
  if (!is.null(ids)) {
    ids <- as.integer(ids)   # só números: evita qualquer texto estranho no SQL
    sql <- sub("/*IDS*/", paste(if (length(ids)) ids else -1L, collapse = ","), sql, fixed = TRUE)
  }
  dbGetQuery(con, sql, params = params)
}
