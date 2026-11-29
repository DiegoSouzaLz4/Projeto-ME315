# Credenciamento docente PPGE — ME315

Site que lê o currículo Lattes, calcula a pontuação de credenciamento (soma dos 4 melhores artigos,
mínimo 1,25) e recomenda revistas para publicar. Bônus: pontuação em uma área específica.

## Como rodar

```r
install.packages(c("DBI", "RSQLite", "xml2", "shiny", "bslib"))
```

1. Coloque as 108 planilhas do SJR soltas em `dados/sjr/` (nome como vem do site: `scimagojr 2025  Subject Area - ... .csv`). Os currículos para teste vão em `dados/lattes/`. Os scripts funcionam de qualquer pasta; também dá para passar a pasta das planilhas: `Rscript criar_banco.R caminho/da/pasta`.
2. `Rscript criar_banco.R` — monta `banco/credenciamento.sqlite` (uma vez).
3. `APP_SENHA=Unicamp Rscript -e 'shiny::runApp()'` — abre o site.
4. Testes: `Rscript testes/testar.R` e `Rscript testes/testar_app.R`.

O R precisa estar em UTF-8 (`LC_ALL=C.UTF-8` no Linux).

## Estrutura

```
app.R                 site (Shiny + bslib), login com senha única (variável APP_SENHA)
criar_banco.R         lê o SJR e monta o banco
R/banco.R             conexão e execução dos arquivos .sql
R/leitura.R          leitura dos CSVs do SJR (ISSN, categorias, normalização) e do Lattes (XML/ZIP, duplicatas)
R/avaliar.R          período com licenças em cascata + liga o R ao SQL (carregar currículo, calcular pontuação)
R/ui_helpers.R       funções de apresentação do site (tabelas e números)
sql/01_esquema.sql    CREATE TABLE com chaves
sql/02_carga.sql      INSERT INTO ... SELECT a partir das tabelas cruas
sql/03_percentis.sql  percentil por área e ano, p_i máximo por área e geral
sql/sessao/           comandos que gravam os dados de quem enviou um currículo
sql/consultas/        uma consulta por pergunta do site
testes/               testes automáticos
```

## Divisão entre R e SQL

**R:** ler arquivos, separar ISSNs e categorias, converter a vírgula decimal do SJR, tirar acentos,
marcar duplicatas, calcular o período com licenças. **SQL (SQLite):** percentis, p_i das revistas,
cruzamento artigo × revista, elegibilidade, 4 melhores, soma, pontuação por área, recomendador.
O SQL usa só o que foi visto em aula (o teste 1 de `testes/testar.R` confere: sem views, CTE,
funções de janela, subconsultas, GROUP_CONCAT, COALESCE, `IS NULL`, `INSERT OR`, `CREATE INDEX`).

## Regras

| Regra | Como está |
|---|---|
| Percentil | por área e ano: maior SJR = 1, menor = 0; `1 − (revistas com SJR maior)/(n − 1)`; empates iguais; revista sem SJR conta no n e vale 0 |
| p_i da revista | máximo entre todas as áreas e os anos 2022 a 2025 |
| Corte | só artigos em revistas com p_i ≥ 0,25 |
| Pontuação | soma dos 4 maiores p_i; credenciado se ≥ 1,25 |
| Período | 4 anos contando o ano do pedido (pendência 1); parental +2; PcD +1; médica + meses/12 (para cima); cascata |
| Duplicatas | mesmo título e ano; mesmo DOI; mesmo título na mesma revista em anos diferentes |

## Publicar no Posit Connect Cloud

1. Rodar `criar_banco.R` (gera `banco/credenciamento.sqlite`).
2. Uma vez, no Console do RStudio: `install.packages("rsconnect")` e `rsconnect::connectCloudUser()` (autoriza a conta no navegador).
3. `source("publicar.R")` envia só `app.R`, `R/`, `sql/`, `www/` e o banco (nunca `dados/` nem `testes/`).
4. A senha do site é `Unicamp` (definida no `app.R`; a variável `APP_SENHA`, se existir, tem prioridade).
