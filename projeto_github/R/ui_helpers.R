# Funções de apresentação usadas pelo site (tabelas e formatação de números)
library(shiny)
num <- function(x, d = 3) ifelse(is.na(x), "", format(round(x, d), nsmall = d, decimal.mark = ","))

tabela_html <- function(df) {
  if (nrow(df) == 0) return(p(class = "text-muted", "Nenhum resultado."))
  tags$div(class = "table-responsive", tags$table(class = "table table-sm table-striped tabela",
    tags$thead(tags$tr(lapply(names(df), tags$th))),
    tags$tbody(lapply(seq_len(nrow(df)), function(i)
      tags$tr(lapply(df[i, , drop = FALSE], function(v) tags$td(ifelse(is.na(v[[1]]), "", as.character(v[[1]])))))))))
}

tabela_artigos <- function(x) {
  tabela_html(data.frame(Ano = x$ano, Artigo = x$titulo, Revista = x$periodico, p = num(x$p), check.names = FALSE))
}

