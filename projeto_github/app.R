# Site do credenciamento docente (Shiny).
# Antes: Rscript criar_banco.R   |   Rodar: APP_SENHA=minhasenha Rscript -e 'shiny::runApp()'
options(shiny.autoload.r = FALSE)
library(shiny)
library(bslib)
if (!file.exists("R/banco.R")) stop("Pasta errada: o R está em ", getwd(), ". Use setwd() para a pasta do projeto (a que tem app.R e a pasta R/) e rode de novo.")
for (f in list.files("R", full.names = TRUE)) source(f, encoding = "UTF-8")

SENHA <- Sys.getenv("APP_SENHA")   # sem a variável, vale a senha padrão abaixo
if (SENHA == "") SENHA <- "Unicamp"
if (!file.exists(Sys.getenv("DB_PATH", "banco/credenciamento.sqlite"))) stop("Rode criar_banco.R primeiro.")

con0 <- conectar()
AREAS   <- consultar(con0, "sql/consultas/areas.sql")$area
ANO_SJR <- dbGetQuery(con0, "SELECT MAX(ano) AS ano FROM ranking")$ano
dbDisconnect(con0)

# ---- interface --------------------------------------------------------------------------
tema <- bs_theme(version = 5, primary = "#1f3a5f", "font-size-base" = "0.95rem")

ui <- page_fluid(
  theme = tema,
  tags$head(tags$link(rel = "stylesheet", href = "estilo.css")),
  uiOutput("tela")
)

tela_login <- card(class = "login", card_header("Credenciamento docente PPGE"),
  passwordInput("senha", "Senha"), actionButton("entrar", "Entrar", class = "btn-primary"))

aba_pontuacao <- nav_panel("Minha pontuação",
  layout_sidebar(
    sidebar = sidebar(width = 330,
      fileInput("lattes", "Currículo Lattes (.xml ou .zip)", accept = c(".xml", ".zip"), buttonLabel = "Escolher", placeholder = "nenhum arquivo"),
      numericInput("ano_pedido", "Ano do pedido", as.integer(format(Sys.Date(), "%Y")), min = 2000, max = 2100),
      h6("Licenças e condições"),
      selectInput("lic_tipo", "Tipo", c("Licença parental" = "parental", "Licença médica" = "medica", "PcD ou dependente com deficiência" = "pcd")),
      numericInput("lic_ano", "Ano da licença", as.integer(format(Sys.Date(), "%Y")) - 1, min = 1980, max = 2100),
      numericInput("lic_meses", "Duração em meses (só médica)", 0, min = 0),
      div(actionButton("lic_add", "Adicionar"), actionButton("lic_limpar", "Limpar", class = "btn-outline-secondary")),
      uiOutput("lic_lista"),
      hr(),
      actionButton("calcular", "Calcular pontuação", class = "btn-primary w-100")),
    uiOutput("resultado")))

aba_publicar <- nav_panel("Onde publicar",
  layout_sidebar(
    sidebar = sidebar(width = 330,
      textInput("termo", "Tema (categoria ou nome da revista)", placeholder = "ex.: statistics, finance"),
      selectInput("area_busca", "Área", c("Todas as áreas", AREAS)),
      sliderInput("faixa", "Faixa de percentil", 0.25, 1, c(0.5, 1), step = 0.05),
      numericInput("limite", "Quantas revistas mostrar", 20, min = 5, max = 200),
      actionButton("buscar", "Buscar revistas", class = "btn-primary w-100"),
      hr(),
      p(class = "text-muted small", "Ou deixe o site sugerir revistas parecidas com as do seu currículo (envie o Lattes na primeira aba)."),
      actionButton("sugerir", "Sugerir pelo meu Lattes", class = "w-100")),
    uiOutput("revistas")))

aba_revista <- nav_panel("Consultar revista",
  layout_sidebar(
    sidebar = sidebar(width = 330,
      textInput("q_revista", "Nome da revista"),
      actionButton("q_buscar", "Procurar", class = "btn-primary w-100"),
      uiOutput("q_escolha")),
    uiOutput("revista_detalhe")))

tela_principal <- navset_card_tab(title = "Credenciamento docente PPGE", aba_pontuacao, aba_publicar, aba_revista)

# ---- servidor ---------------------------------------------------------------------------
server <- function(input, output, session) {
  con <- conectar()
  sessao <- session$token
  session$onSessionEnded(function() {
    rodar_sql(con, "sql/sessao/limpar.sql", list(sessao = sessao))
    dbDisconnect(con)
  })

  logado <- reactiveVal(FALSE)
  output$tela <- renderUI(if (logado()) tela_principal else tela_login)
  observeEvent(input$entrar, {
    if (identical(input$senha, SENHA)) logado(TRUE) else showNotification("Senha incorreta.", type = "error")
  })

  # ---- licenças -------------------------------------------------------------------------
  licencas <- reactiveVal(data.frame(tipo = character(), ano = integer(), meses = numeric()))
  observeEvent(input$lic_add, {
    nova <- data.frame(tipo = input$lic_tipo, ano = if (input$lic_tipo == "pcd") NA_integer_ else as.integer(input$lic_ano),
                       meses = if (input$lic_tipo == "medica") input$lic_meses else 0)
    licencas(rbind(licencas(), nova))
  })
  observeEvent(input$lic_limpar, licencas(licencas()[0, ]))
  output$lic_lista <- renderUI({
    l <- licencas()
    if (nrow(l) == 0) return(NULL)
    nomes <- c(parental = "Parental", medica = "Médica", pcd = "PcD")
    tags$ul(class = "small mt-2", lapply(seq_len(nrow(l)), function(i)
      tags$li(paste0(nomes[[l$tipo[i]]], if (!is.na(l$ano[i])) paste0(", ", l$ano[i]), if (l$meses[i] > 0) paste0(", ", l$meses[i], " meses")))))
  })

  # ---- currículo ------------------------------------------------------------------------
  cv <- reactiveVal(NULL)
  observeEvent(input$lattes, {
    r <- tryCatch({
      x <- ler_lattes(input$lattes$datapath[1])
      carregar_curriculo(con, sessao, x)
      x
    }, error = function(e) { showNotification(paste("Não consegui ler o currículo:", conditionMessage(e)), type = "error"); NULL })
    cv(r)
    if (!is.null(r)) showNotification(sprintf("%s: %d artigos publicados lidos (%d duplicatas ignoradas).",
      r$nome, nrow(r$artigos), sum(r$artigos$duplicado)), type = "message")
  })

  # ---- pontuação ------------------------------------------------------------------------
  res <- reactiveVal(NULL)
  observeEvent(input$calcular, {
    req(cv(), input$ano_pedido)
    r <- avaliar(con, sessao, input$ano_pedido, licencas())
    r$por_area <- pontuacao_por_area(con, sessao)
    selecao(r$top4$id_artigo)
    res(r)
  })

  # artigos marcados: a cada cálculo voltam a ser os 4 melhores; o docente pode trocar depois
  selecao <- reactiveVal(integer())
  observeEvent(input$troca, selecao(as.integer(input$troca)), ignoreNULL = FALSE, ignoreInit = TRUE)
  escolhidos <- reactive(head(selecao(), 4))
  soma <- reactive(somar(con, sessao, escolhidos()))

  output$resultado <- renderUI({
    if (is.null(res())) return(p(class = "text-muted", "Envie o currículo, informe o ano do pedido e as licenças e clique em Calcular."))
    tagList(uiOutput("resumo"), uiOutput("detalhes"))
  })

  # muda quando o docente troca os artigos
  output$resumo <- renderUI({
    r <- res(); req(r)
    ok <- round(soma(), 6) >= 1.25
    tagList(
      layout_columns(col_widths = c(4, 4, 4),
        value_box("Pontuação (mínimo 1,250)", num(soma()), theme = if (ok) "success" else "danger"),
        value_box("Decisão", if (ok) "Credenciado" else "Não credenciado", theme = if (ok) "success" else "danger"),
        value_box("Artigos considerados", sprintf("%d a %d", r$periodo[["ini"]], r$periodo[["fim"]]), theme = "secondary")),
      if (length(selecao()) > 4) div(class = "alert alert-warning", "Só os 4 primeiros artigos marcados entram na soma."),
      card(card_header("Artigos que entram na soma"), tabela_artigos(r$elegiveis[r$elegiveis$id_artigo %in% escolhidos(), ])))
  })

  # só muda quando se calcula de novo (senão a lista fecharia a cada clique)
  output$detalhes <- renderUI({
    r <- res(); req(r)
    el <- r$elegiveis
    opcoes <- setNames(el$id_artigo, sprintf("%s  |  %s  |  %s", num(el$p), el$ano, substr(el$titulo, 1, 80)))
    accordion(open = FALSE,
      accordion_panel("Trocar artigos (lista de todos os elegíveis)",
        p(class = "small text-muted", "Marque até 4 artigos. A pontuação e a decisão acima são recalculadas."),
        checkboxGroupInput("troca", NULL, choices = opcoes, selected = isolate(selecao()), width = "100%")),
      accordion_panel("Todos os artigos do currículo",
        tabela_html(data.frame(Ano = r$artigos$ano, Artigo = r$artigos$titulo, Revista = r$artigos$periodico,
                               `p da revista` = num(r$artigos$p_revista), Situação = r$artigos$situacao, check.names = FALSE)),
        downloadButton("baixar", "Baixar tabela (CSV)", class = "btn-sm")),
      accordion_panel(sprintf("Revistas não encontradas no SJR (%d)", nrow(r$nao_encontrados)),
        tabela_html(data.frame(Ano = r$nao_encontrados$ano, Artigo = r$nao_encontrados$titulo,
                               Revista = r$nao_encontrados$periodico, ISSN = r$nao_encontrados$issn))),
      accordion_panel("Pontuação em uma área específica (bônus)",
        tabela_html(data.frame(Área = r$por_area$area, Artigos = r$por_area$artigos, Pontuação = num(r$por_area$pontuacao),
                               `Atinge 1,25` = ifelse(round(r$por_area$pontuacao, 6) >= 1.25, "sim", ""), check.names = FALSE))))
  })

  output$baixar <- downloadHandler(
    filename = function() "artigos_avaliados.csv",
    content = function(file) write.csv2(res()$artigos, file, row.names = FALSE, na = ""))

  # ---- onde publicar --------------------------------------------------------------------
  revistas <- reactiveVal(NULL)
  com_categorias <- function(x) {
    x$Categorias <- vapply(x$sourceid, function(s) {
      paste(consultar(con, "sql/consultas/categorias_revista.sql", list(sourceid = s, ano = ANO_SJR))$categoria, collapse = "; ")
    }, character(1))
    x
  }
  observeEvent(input$buscar, {
    pars <- list(termo = paste0("%", trimws(input$termo), "%"), minimo = input$faixa[1], maximo = input$faixa[2],
                 limite = input$limite)
    if (input$area_busca == "Todas as áreas") {
      x <- consultar(con, "sql/consultas/recomendar.sql", pars)
    } else {
      x <- consultar(con, "sql/consultas/recomendar_area.sql", c(pars, area = input$area_busca))
    }
    revistas(list(titulo = sprintf("Revistas encontradas: %d (percentil de %s a %s)", nrow(x), num(input$faixa[1], 2), num(input$faixa[2], 2)),
                   dados = com_categorias(x)))
  })
  observeEvent(input$sugerir, {
    if (is.null(cv())) return(showNotification("Envie o currículo na primeira aba.", type = "warning"))
    x <- consultar(con, "sql/consultas/sugestoes.sql", list(sessao = sessao, ano = ANO_SJR, minimo = input$faixa[1], limite = input$limite))
    revistas(list(titulo = "Revistas parecidas com as do seu currículo", dados = com_categorias(x)))
  })
  output$revistas <- renderUI({
    r <- revistas()
    if (is.null(r)) return(p(class = "text-muted", "Busque por um tema ou peça sugestões a partir do seu currículo."))
    d <- r$dados
    card(card_header(r$titulo), tabela_html(data.frame(Revista = d$titulo, Percentil = num(d$percentil), Categorias = d$Categorias)))
  })

  # ---- consultar revista ----------------------------------------------------------------
  achadas <- reactiveVal(data.frame(sourceid = numeric(), titulo = character()))
  observeEvent(input$q_buscar, {
    termo <- normalizar_texto(input$q_revista)
    req(!is.na(termo))
    achadas(consultar(con, "sql/consultas/buscar_revista.sql", list(termo = paste0("%", termo, "%"))))
  })
  output$q_escolha <- renderUI({
    a <- achadas()
    if (nrow(a) == 0) return(NULL)
    selectInput("q_revista_id", "Revista", setNames(a$sourceid, a$titulo))
  })
  output$revista_detalhe <- renderUI({
    req(input$q_revista_id)
    h <- consultar(con, "sql/consultas/historico_revista.sql", list(sourceid = input$q_revista_id))
    tagList(
      card(card_header("Percentil por área e ano"),
           plotOutput("grafico", height = 260),
           tabela_html(data.frame(Área = h$area, Ano = h$ano, SJR = num(h$sjr), Percentil = num(h$percentil)))),
      card(card_header("E se eu publicar aqui?"),
           actionButton("simular", "Simular um novo artigo nesta revista", class = "btn-sm"),
           uiOutput("simulacao")))
  })
  output$grafico <- renderPlot({
    req(input$q_revista_id)
    h <- consultar(con, "sql/consultas/historico_revista.sql", list(sourceid = input$q_revista_id))
    par(mar = c(4, 4, 1, 1))
    plot(NA, xlim = range(h$ano), ylim = c(0, 1), xlab = "Ano", ylab = "Percentil", xaxt = "n")
    axis(1, at = unique(h$ano))
    abline(h = 0.25, lty = 2, col = "grey60")
    for (a in unique(h$area)) lines(h$ano[h$area == a], h$percentil[h$area == a], type = "b", pch = 19, col = "#1f3a5f")
  })
  output$simulacao <- renderUI({
    req(input$simular, input$q_revista_id)
    if (is.null(res())) return(p(class = "text-muted", "Calcule sua pontuação na primeira aba primeiro."))
    s <- consultar(con, "sql/consultas/simular.sql", list(sessao = sessao, sourceid = input$q_revista_id))
    tagList(p(sprintf("Pontuação atual: %s  →  com um artigo nesta revista: %s", num(res()$pontuacao), num(sum(s$p)))),
            tabela_html(data.frame(Artigo = s$titulo, p = num(s$p))))
  })
}

shinyApp(ui, server)
