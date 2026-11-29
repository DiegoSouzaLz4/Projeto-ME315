# Período dos artigos (licenças em cascata) e ligação do R com o SQL

# ======== PERÍODO ========
# Período dos artigos (Artigo Y), com licenças em cascata.
#
# licencas: data.frame com colunas
#   tipo  = "parental" | "pcd" | "medica"
#   ano   = ano da licença (o PcD vale sempre; o ano é ignorado)
#   meses = duração em meses (só para "medica")
#
# Regras (confirmadas com o professor, exceto onde marcado):
#   período base .......... 4 anos, contando o ano do pedido  [pendência 1]
#   parental .............. +2 anos (período de 6)
#   PcD ................... +1 ano  (período de 5)             [pendência 3]
#   parental e PcD juntos . vale o maior (+2)
#   médica ................ + duração em anos, arredondando para cima
#   cascata ............... licença que cai dentro do período já estendido estende de novo
calcular_periodo <- function(ano_pedido, licencas = NULL, anos_base = 4) {
  ini <- ano_pedido - anos_base + 1
  if (!is.null(licencas) && nrow(licencas) > 0) {
    usada <- rep(FALSE, nrow(licencas))
    repeat {
      cai <- !usada & (licencas$tipo == "pcd" | (licencas$ano >= ini & licencas$ano <= ano_pedido))
      if (!any(cai)) break
      familia <- max(c(0, ifelse(licencas$tipo[cai] == "parental", 2,
                          ifelse(licencas$tipo[cai] == "pcd", 1, 0))))
      medica  <- sum(ceiling(licencas$meses[cai & licencas$tipo == "medica"] / 12))
      ini <- ini - familia - medica
      usada <- usada | cai
    }
  }
  c(ini = ini, fim = ano_pedido)
}

# ======== AVALIAÇÃO ========
# Liga o R ao SQL: grava o currículo do docente, cruza com as revistas e calcula a pontuação.
# `sessao` identifica quem enviou o currículo (no site, o código da sessão do navegador).

carregar_curriculo <- function(con, sessao, cv) {
  rodar_sql(con, "sql/sessao/limpar.sql", list(sessao = sessao))
  a <- cv$artigos[!cv$artigos$duplicado, c("titulo", "ano", "periodico", "issn", "periodico_norm")]
  if (nrow(a) > 0) {
    a$sessao <- sessao
    dbAppendTable(con, "artigo", a)
  }
  rodar_sql(con, "sql/sessao/cruzar.sql", list(sessao = sessao))
  invisible(nrow(a))
}

somar <- function(con, sessao, ids) {
  s <- consultar(con, "sql/consultas/soma.sql", list(sessao = sessao), ids = ids)$pontuacao
  if (is.na(s)) 0 else s
}

avaliar <- function(con, sessao, ano_pedido, licencas = NULL, minimo = 0.25) {
  per <- calcular_periodo(ano_pedido, licencas)
  rodar_sql(con, "sql/sessao/pontuar.sql",
            list(sessao = sessao, ini = per[["ini"]], fim = per[["fim"]], minimo = minimo))
  top4 <- consultar(con, "sql/consultas/elegiveis.sql", list(sessao = sessao, limite = 4))
  soma <- somar(con, sessao, top4$id_artigo)
  list(periodo        = per,
       pontuacao      = soma,
       credenciado    = round(soma, 6) >= 1.25,
       top4           = top4,
       elegiveis      = consultar(con, "sql/consultas/elegiveis.sql", list(sessao = sessao, limite = 1000)),
       artigos        = consultar(con, "sql/consultas/artigos_periodo.sql",
                                  list(sessao = sessao, ini = per[["ini"]], fim = per[["fim"]])),
       nao_encontrados = consultar(con, "sql/consultas/nao_encontrados.sql", list(sessao = sessao)))
}

# Bônus: pontuação (soma dos 4 melhores) em cada área onde o docente tem artigo elegível
pontuacao_por_area <- function(con, sessao) {
  areas <- consultar(con, "sql/consultas/areas_do_docente.sql", list(sessao = sessao))$area
  linhas <- lapply(areas, function(ar) {
    x <- consultar(con, "sql/consultas/pontuacao_area.sql", list(sessao = sessao, area = ar))
    data.frame(area = ar, artigos = nrow(x), pontuacao = sum(x$p))
  })
  if (length(linhas) == 0) return(data.frame(area = character(), artigos = integer(), pontuacao = numeric()))
  r <- do.call(rbind, linhas)
  r[order(-r$pontuacao), ]
}
