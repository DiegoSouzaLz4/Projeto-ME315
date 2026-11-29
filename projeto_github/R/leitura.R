# Leitura dos dados de entrada: CSVs do SJR (usado por criar_banco.R) e currículo Lattes (usado pelo site)

# ======== SJR ========
# Leitura das planilhas do SJR e normalização de textos (o SQLite não faz isso bem)

# "Revista Econômica (Impresso)" -> "revista economica impresso"
normalizar_texto <- function(x) {
  x <- enc2utf8(as.character(x))
  acentos <- "áàâãäéèêëíìîïóòôõöúùûüçñ"
  letras  <- "aaaaaeeeeiiiiooooouuuucn"
  maiusc  <- "ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ"
  x <- chartr(paste0(acentos, maiusc), paste0(letras, letras), x)
  x <- gsub("&", " and ", tolower(x), fixed = TRUE)
  x <- trimws(gsub("\\s+", " ", gsub("[^a-z0-9 ]", " ", x)))
  x[x == ""] <- NA
  x
}

# ISSN: sem hífen, maiúsculo, 8 caracteres (completa zeros), sempre TEXTO
limpar_issn <- function(x) {
  x <- toupper(gsub("[^0-9Xx]", "", as.character(x)))
  x[x == ""] <- NA
  falta <- ifelse(is.na(x), 0, pmax(0, 8 - nchar(x)))
  ifelse(is.na(x), NA, paste0(strrep("0", falta), x))
}

# Lê as 108 planilhas. Ano e área vêm do NOME do arquivo (não existem dentro do CSV).
# Aceita "scimagojr 2025  Subject Area - Chemical Engineering.csv" e a versão com "_".
# Devolve quatro tabelas já na forma que o SQL espera.
ler_sjr <- function(pasta) {
  arquivos <- list.files(pasta, pattern = "\\.csv$", full.names = TRUE)
  if (length(arquivos) == 0)
    stop("Nenhum arquivo .csv em \"", normalizePath(pasta, mustWork = FALSE), "\".\n",
         "Coloque as planilhas do SJR nessa pasta ou passe a pasta: Rscript criar_banco.R caminho/da/pasta", call. = FALSE)
  ranking <- revista <- issn <- categoria <- list()

  for (arq in arquivos) {
    nome <- gsub("_", " ", basename(arq))
    m <- regmatches(nome, regexec("scimagojr\\s+(\\d{4})\\s+Subject\\s+Area\\s*-\\s*(.+)\\.csv$",
                                  nome, ignore.case = TRUE))[[1]]
    if (length(m) == 0) stop("Nome de arquivo fora do padrão: ", basename(arq))
    ano <- as.integer(m[2]); area <- trimws(m[3])

    d <- read.table(arq, sep = ";", header = TRUE, quote = "\"", colClasses = "character",
                    check.names = FALSE, fileEncoding = "UTF-8-BOM", comment.char = "",
                    na.strings = character(0))
    d <- d[!duplicated(d$Sourceid), ]

    # SJR usa vírgula decimal; revista sem SJR vale 0
    sjr <- suppressWarnings(as.numeric(sub(",", ".", d$SJR, fixed = TRUE)))
    sjr[is.na(sjr)] <- 0
    ranking[[arq]] <- data.frame(sourceid = d$Sourceid, area = area, ano = ano, sjr = sjr)
    revista[[arq]] <- data.frame(sourceid = d$Sourceid, ano = ano, titulo = trimws(d$Title))

    # um ISSN por linha ("15461696, 10870156")
    p <- strsplit(d$Issn, ",", fixed = TRUE)
    issn[[arq]] <- data.frame(sourceid = rep(d$Sourceid, lengths(p)), issn = limpar_issn(unlist(p)))

    # uma categoria por linha ("Catalysis (Q1); Biotechnology (Q2)")
    p <- strsplit(d$Categories, "; ", fixed = TRUE)
    item <- trimws(unlist(p))
    tem_q <- grepl("\\(Q[1-4]\\)$", item)
    categoria[[arq]] <- data.frame(
      sourceid  = rep(d$Sourceid, lengths(p)),
      ano       = rep(ano, length(item)),
      categoria = sub("\\s*\\(Q[1-4]\\)$", "", item),
      quartil   = ifelse(tem_q, sub(".*\\((Q[1-4])\\)$", "\\1", item), NA_character_))
  }

  # a revista pode mudar de nome entre anos: fica o título do ano mais recente
  revista <- do.call(rbind, revista)
  revista <- revista[order(-revista$ano), ]
  revista <- revista[!duplicated(revista$sourceid), c("sourceid", "titulo")]
  revista$titulo_norm <- normalizar_texto(revista$titulo)

  issn <- do.call(rbind, issn)
  list(revista   = revista,
       issn      = issn[!is.na(issn$issn), ],
       categoria = do.call(rbind, categoria),
       ranking   = do.call(rbind, ranking))
}

# Grava as tabelas cruas; o SQL (sql/02 e 03) monta o resto.
gravar_sjr <- function(con, sjr) {
  dbAppendTable(con, "revista_cru",   sjr$revista)
  dbAppendTable(con, "issn_cru",      sjr$issn)
  dbAppendTable(con, "categoria_cru", sjr$categoria)
  dbAppendTable(con, "ranking_cru",   sjr$ranking)
  invisible(TRUE)
}

# ======== LATTES ========
# Leitura do currículo Lattes (.xml ou .zip) e remoção de duplicatas
suppressPackageStartupMessages(library(xml2))

# Devolve list(id, nome, artigos). Só "artigos publicados" (os aceitos ficam de fora).
ler_lattes <- function(arquivo) {
  nome_arquivo <- basename(arquivo)
  if (grepl("\\.zip$", arquivo, ignore.case = TRUE)) {
    tmp <- tempfile()
    unzip(arquivo, exdir = tmp)
    arquivo <- list.files(tmp, pattern = "\\.xml$", full.names = TRUE, recursive = TRUE, ignore.case = TRUE)[1]
    if (is.na(arquivo)) stop("Nenhum XML dentro do zip")
  }
  # O Lattes declara ISO-8859-1. Se o arquivo já foi regravado em UTF-8, usa UTF-8.
  bytes <- readBin(arquivo, "raw", file.size(arquivo))
  codificacao <- if (validUTF8(rawToChar(bytes))) "UTF-8" else "ISO-8859-1"
  doc <- read_xml(arquivo, encoding = codificacao)

  id <- xml_attr(xml_root(doc), "NUMERO-IDENTIFICADOR")
  if (is.na(id) || id == "") id <- tools::file_path_sans_ext(nome_arquivo)
  nome <- xml_attr(xml_find_first(doc, "//DADOS-GERAIS"), "NOME-COMPLETO")

  arts <- xml_find_all(doc, "//ARTIGO-PUBLICADO")
  pegar <- function(tag, atributo) xml_attr(xml_find_first(arts, paste0("./", tag)), atributo)
  a <- data.frame(
    titulo    = pegar("DADOS-BASICOS-DO-ARTIGO", "TITULO-DO-ARTIGO"),
    ano       = suppressWarnings(as.integer(pegar("DADOS-BASICOS-DO-ARTIGO", "ANO-DO-ARTIGO"))),
    doi       = pegar("DADOS-BASICOS-DO-ARTIGO", "DOI"),
    periodico = pegar("DETALHAMENTO-DO-ARTIGO", "TITULO-DO-PERIODICO-OU-REVISTA"),
    issn      = limpar_issn(pegar("DETALHAMENTO-DO-ARTIGO", "ISSN")),
    stringsAsFactors = FALSE)
  a$doi <- tolower(sub("^(https?://(dx\\.)?doi\\.org/|doi:)", "", trimws(a$doi), ignore.case = TRUE))
  a$doi[a$doi %in% ""] <- NA
  a$titulo_norm    <- normalizar_texto(a$titulo)
  a$periodico_norm <- normalizar_texto(a$periodico)
  list(id = id, nome = nome, artigos = marcar_duplicatas(a))
}

# Marca duplicatas (fica a cópia mais recente / mais completa). Regras:
#  1) mesmo título e mesmo ano; 2) mesmo DOI; 3) mesmo título na mesma revista, em anos diferentes.
marcar_duplicatas <- function(a) {
  a <- a[order(-a$ano, is.na(a$doi), is.na(a$issn)), ]
  repetido <- function(chave) !is.na(chave) & duplicated(chave)
  revista <- ifelse(is.na(a$issn), a$periodico_norm, a$issn)
  a$duplicado <- repetido(ifelse(is.na(a$titulo_norm), NA, paste(a$titulo_norm, a$ano))) |
                 repetido(a$doi) |
                 repetido(ifelse(is.na(a$titulo_norm) | is.na(revista), NA, paste(a$titulo_norm, revista)))
  rownames(a) <- NULL
  a
}
