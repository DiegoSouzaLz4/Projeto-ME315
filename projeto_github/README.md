# Credenciamento docente PPGE — Trabalho final de ME315 (Banco de Dados)
Diego Leite de Souza (182745), Pedro Rocha Teixeira (253670), Eduardo
Gomes (183541), Eduardo de Castro Costa (244087)
2026-03-12

> **Acesse o site:**
> <https://86i8g5-diego-leite0de0souza.shinyapps.io/credenciamento_docente_ppge/>
>
> **Senha:** `Unicamp`

## O que o trabalho faz

Um site em Shiny que ajuda docentes e pós-doutorandos no credenciamento
do PPGE:

1.  **Minha pontuação:** o docente envia o currículo Lattes (`.xml` ou
    `.zip`), informa o ano do pedido e eventuais licenças, e o site
    devolve a pontuação, os 4 melhores artigos e a decisão (credenciado
    se a soma for de pelo menos 1,25). O docente também pode trocar os 4
    artigos escolhidos.
2.  **Onde publicar:** recomenda revistas por tema, por área e por faixa
    de percentil, e sugere revistas parecidas com as do próprio
    currículo.
3.  **Consultar revista:** mostra o percentil da revista por área e ano
    e simula o efeito de publicar mais um artigo nela.
4.  **Bônus:** pontuação do docente em cada área específica do SJR.

A nota de cada revista vem das 108 planilhas do SCImago (SJR): 27 áreas,
de 2022 a 2025. O grosso do trabalho é feito em **SQLite dentro do R**,
com SQL só do que foi visto em aula.

## Visão geral: quem chama quem

``` mermaid
flowchart LR
    A["108 planilhas do SJR<br/>dados/sjr/*.csv"] --> B["criar_banco.R<br/>(roda uma vez)"]
    B -->|"ler_sjr() e gravar_sjr()<br/>R/leitura.R"| C[("banco/<br/>credenciamento.sqlite")]
    B -->|"rodar_sql()<br/>sql/01, 02 e 03"| C
    C --> D["app.R<br/>site Shiny"]
    L["Currículo Lattes<br/>.xml ou .zip"] --> D
    D -->|"R/leitura.R<br/>R/avaliar.R<br/>R/banco.R"| E["sql/sessao/*.sql<br/>sql/consultas/*.sql"]
    E --> C
    D --> F["Docente vê pontuação,<br/>4 melhores artigos e revistas"]
    D -.->|"publicar.R"| G["shinyapps.io"]
```

O R lê arquivos, trata texto e monta a tela. O SQL faz as contas:
percentis, cruzamento entre artigos e revistas, elegibilidade, soma dos
4 melhores, pontuação por área e recomendação de revistas.

## Divisão entre R e SQL

| Fica no R | Fica no SQL (SQLite) |
|----|----|
| Ler as planilhas do SJR e o XML do Lattes | Percentil de cada revista por área e ano |
| Separar ISSNs e categorias que vêm juntos em uma célula | Melhor percentil da revista (p_i) |
| Tirar acentos e normalizar ISSN e títulos | Cruzamento artigo × revista (por ISSN, depois por nome) |
| Marcar artigos duplicados | Corte de 0,25, ordenação e 4 melhores |
| Calcular o período dos artigos com licenças em cascata | Soma da pontuação e pontuação por área |
| Montar a tela (Shiny) | Recomendação, histórico e simulação de revistas |

## Arquivos e o que cada um faz

| Arquivo | O que faz |
|----|----|
| `criar_banco.R` | Roda uma vez: lê as planilhas do SJR e monta `banco/credenciamento.sqlite`. Só troca o banco antigo se tudo der certo. |
| `app.R` | O site Shiny: login, as 3 abas e a chamada das funções de R e dos arquivos SQL. |
| `publicar.R` | Publica o site no shinyapps.io enviando só o necessário (`app.R`, `R/`, `sql/`, `www/` e o banco). |
| `R/banco.R` | `conectar()` abre o SQLite com chaves estrangeiras ligadas. `rodar_sql()` executa um arquivo `.sql` com vários comandos. `consultar()` executa um `SELECT` de um arquivo `.sql` e devolve uma tabela. Os parâmetros entram como `:nome`. |
| `R/leitura.R` | `ler_sjr()` e `gravar_sjr()` (planilhas do SJR); `ler_lattes()` e `marcar_duplicatas()` (currículo); `normalizar_texto()` e `limpar_issn()`. |
| `R/avaliar.R` | `calcular_periodo()` (licenças em cascata), `carregar_curriculo()`, `avaliar()`, `somar()` e `pontuacao_por_area()`. Liga o R ao SQL. |
| `R/ui_helpers.R` | Funções de apresentação: tabelas HTML e formatação de números. |
| `sql/01_esquema.sql` | Cria as tabelas, com chaves primárias e estrangeiras. |
| `sql/02_carga.sql` | Passa os dados das tabelas cruas (gravadas pelo R) para as tabelas finais. |
| `sql/03_percentis.sql` | Calcula o percentil por área e ano e o p_i de cada revista. |
| `sql/sessao/` | Comandos que gravam e calculam os dados de quem enviou um currículo. |
| `sql/consultas/` | Uma consulta por pergunta do site. |
| `www/estilo.css` | Ajustes visuais pequenos. |
| `testes/` | Testes automáticos (`testar.R` e `testar_app.R`) e 4 planilhas de exemplo. |
| `.github/workflows/testes.yml` | Roda os testes a cada push no GitHub. |

## Quais arquivos SQL cada função chama

| Arquivo SQL | Quem chama | O que faz |
|----|----|----|
| `01_esquema.sql` | `criar_banco.R` | Cria as tabelas |
| `02_carga.sql` | `criar_banco.R` | Carga das tabelas finais |
| `03_percentis.sql` | `criar_banco.R` | Percentis e p_i |
| `sessao/limpar.sql` | `carregar_curriculo()` e `app.R` (ao fechar a sessão) | Apaga os dados da sessão |
| `sessao/cruzar.sql` | `carregar_curriculo()` | Liga cada artigo a uma revista do SJR |
| `sessao/pontuar.sql` | `avaliar()` | p_i de cada artigo do período e por área |
| `consultas/elegiveis.sql` | `avaliar()` | Artigos elegíveis, do maior para o menor (4 melhores) |
| `consultas/soma.sql` | `somar()` | Soma dos artigos escolhidos |
| `consultas/artigos_periodo.sql` | `avaliar()` | Situação de cada artigo do currículo |
| `consultas/nao_encontrados.sql` | `avaliar()` | Artigos cuja revista não está no SJR |
| `consultas/areas_do_docente.sql` | `pontuacao_por_area()` | Áreas em que o docente tem artigo elegível |
| `consultas/pontuacao_area.sql` | `pontuacao_por_area()` | 4 melhores artigos de uma área |
| `consultas/areas.sql` | `app.R` | Lista de áreas para o menu |
| `consultas/recomendar.sql` | `app.R` (aba Onde publicar) | Revistas por tema, em qualquer área |
| `consultas/recomendar_area.sql` | `app.R` (aba Onde publicar) | Revistas por tema, em uma área |
| `consultas/sugestoes.sql` | `app.R` (aba Onde publicar) | Revistas parecidas com as do currículo |
| `consultas/categorias_revista.sql` | `app.R` | Categorias mostradas nas listas |
| `consultas/buscar_revista.sql` | `app.R` (aba Consultar revista) | Procura revista pelo nome |
| `consultas/historico_revista.sql` | `app.R` (aba Consultar revista) | Percentil por área e ano |
| `consultas/simular.sql` | `app.R` (aba Consultar revista) | Efeito de um artigo novo |

## Passo a passo 1: criar o banco

``` mermaid
flowchart TD
    S["Rscript criar_banco.R"] --> A["1) rodar_sql 01_esquema.sql<br/>cria as tabelas"]
    A --> B["2) ler_sjr() lê os 108 CSVs<br/>gravar_sjr() grava nas tabelas *_cru"]
    B --> C["3) rodar_sql 02_carga.sql<br/>INSERT INTO ... SELECT"]
    C --> D["4) rodar_sql 03_percentis.sql<br/>percentil, pmax por área, pmax geral"]
    D --> E["Apaga as tabelas *_cru<br/>VACUUM e troca o banco antigo"]
```

O ano e a área de cada revista vêm do **nome do arquivo** da planilha,
porque não existem dentro do CSV. Revistas sem SJR entram no total da
área e valem 0.

## Passo a passo 2: o que acontece quando o docente usa o site

``` mermaid
sequenceDiagram
    actor D as Docente
    participant A as app.R
    participant L as R/leitura.R
    participant V as R/avaliar.R
    participant B as R/banco.R
    participant Q as SQLite e sql/*.sql
    D->>A: envia o currículo Lattes
    A->>L: ler_lattes(arquivo)
    L-->>A: nome e artigos, duplicatas marcadas
    A->>V: carregar_curriculo(con, sessao, cv)
    V->>B: rodar_sql(sessao/limpar.sql)
    B->>Q: DELETE dos dados antigos da sessão
    V->>Q: dbAppendTable(artigo)
    V->>B: rodar_sql(sessao/cruzar.sql)
    B->>Q: liga artigo a revista, ISSN e depois nome
    D->>A: ano do pedido, licenças e Calcular
    A->>V: avaliar(con, sessao, ano, licencas)
    V->>V: calcular_periodo()
    V->>B: rodar_sql(sessao/pontuar.sql)
    B->>Q: grava artigo_pontuacao e artigo_area
    V->>B: consultar(elegiveis, artigos_periodo, nao_encontrados)
    B->>Q: SELECT
    V-->>A: período, pontuação, 4 melhores, situação dos artigos
    A-->>D: pontuação, decisão e tabelas
```

Cada pessoa no site tem uma `sessao` (o código da sessão do navegador).
Todas as tabelas do docente guardam essa coluna, e ao fechar o site
`limpar.sql` apaga as linhas dela. Assim, vários professores usam o
mesmo banco sem misturar currículos.

## Modelo de dados

``` mermaid
erDiagram
    revista ||--o{ revista_issn : "tem"
    revista ||--o{ revista_categoria : "tem"
    revista ||--o{ ranking : "tem"
    revista ||--o{ revista_area_pmax : "tem"
    revista ||--|| revista_pmax : "tem"
    artigo ||--o{ artigo_revista : "liga"
    revista ||--o{ artigo_revista : "liga"
    artigo ||--o| artigo_pontuacao : "tem"
    artigo ||--o{ artigo_area : "tem"
    artigo ||--o| artigo_pendente : "pode estar"
    revista {
        INTEGER sourceid PK
        TEXT titulo
        TEXT titulo_norm
    }
    revista_issn {
        TEXT issn PK
        INTEGER sourceid PK
    }
    ranking {
        TEXT area PK
        INTEGER ano PK
        INTEGER sourceid PK
        REAL sjr
        REAL percentil
    }
    revista_area_pmax {
        INTEGER sourceid PK
        TEXT area PK
        REAL pmax
    }
    revista_pmax {
        INTEGER sourceid PK
        REAL pmax
    }
    artigo {
        INTEGER id_artigo PK
        TEXT sessao
        TEXT titulo
        INTEGER ano
        TEXT issn
    }
    artigo_revista {
        INTEGER id_artigo PK
        INTEGER sourceid PK
        TEXT via
    }
    artigo_pontuacao {
        INTEGER id_artigo PK
        REAL p
    }
    artigo_area {
        INTEGER id_artigo PK
        TEXT area PK
        REAL p
    }
```

Além dessas, `area_ano_n` guarda quantas revistas há em cada área e ano
(o `n` do percentil), `revista_categoria` guarda as categorias de cada
revista por ano e `artigo_pendente` marca os artigos que o ISSN não
resolveu.

## Regras implementadas

| Regra | Como está |
|----|----|
| Percentil | Dentro de cada área e ano: maior SJR vale 1 e menor vale 0, com a fórmula `1 − (nº de revistas com SJR maior) / (n − 1)`. Empates têm o mesmo valor. |
| p_i da revista | Máximo do percentil entre todas as áreas e entre 2022 e 2025. |
| Corte | Só entram artigos em revistas com p_i ≥ 0,25. |
| Pontuação | Soma dos 4 maiores p_i. Credenciado se a soma for ≥ 1,25. |
| Artigos | Só “artigos publicados” do Lattes (aceitos ficam de fora). |
| Período | 4 anos contando o ano do pedido. Licença parental soma 2 anos; PcD soma 1; licença médica soma a duração em anos, arredondando para cima. Licenças que caem no período já estendido estendem de novo (cascata). |
| Duplicatas | Mesmo título e ano; mesmo DOI; mesmo título na mesma revista em anos diferentes. |
| Cruzamento | Primeiro por ISSN; os que não achou vão para o título normalizado da revista. |
| Revista fora do SJR | O artigo não conta e aparece na lista “Revistas não encontradas no SJR”. |

## Bônus e extras

- **Pontuação por área específica:** tabela com a soma dos 4 melhores
  artigos do docente em cada área onde ele tem artigo elegível
  (`pontuar.sql` e `pontuacao_area.sql`).
- **Trocar os 4 artigos:** o docente marca outros artigos e a soma é
  recalculada na hora (`soma.sql`).
- **Sugerir pelo meu Lattes:** revistas parecidas com as do currículo,
  usando as categorias em comum (`sugestoes.sql`, com self-join).
- **E se eu publicar aqui?:** soma atual contra a soma com um artigo
  novo na revista escolhida (`simular.sql`, com `UNION ALL`).
- **Situação de cada artigo:** fora do período, abaixo de 0,25, elegível
  ou revista não encontrada (`artigos_periodo.sql`, com `CASE WHEN`).

![Painel de artigos cujas revistas não estão nas planilhas do
SJR](imagens/revistas_nao_encontradas.png)

## SQL usado versus o visto em aula

O SQL usa apenas `SELECT`, `WHERE`, `ORDER BY`, `LIMIT`, `DISTINCT`,
`LIKE`, `BETWEEN`, `IN`, `COUNT`, `MAX`, `SUM`, `GROUP BY`, `ROUND`,
`CASE WHEN`, `INNER JOIN`, `LEFT JOIN`, self-join, `UNION ALL`,
`EXCEPT`, `CREATE TABLE` com chaves, `INSERT INTO ... VALUES/SELECT`,
`DELETE`, `DROP TABLE IF EXISTS` e `PRAGMA foreign_keys`. Não usa views,
`WITH`, funções de janela, subconsultas, `GROUP_CONCAT` nem `COALESCE`.
O teste 1 de `testes/testar.R` confere isso automaticamente em todos os
`.sql`.

## Testes

- `testes/testar.R`: (1) o SQL só usa o que foi visto em aula; (2) o
  percentil do SQL é igual a um cálculo independente feito em R direto
  dos CSVs; (3) o período com licenças em cascata; (4) um currículo
  sintético com resposta conhecida; (5) estrutura e robustez com
  currículos reais.
- `testes/testar_app.R`: testa o servidor do site sem abrir o navegador
  (`shiny::testServer`): login, envio do currículo, licenças, troca de
  artigos, busca de revistas e simulação.
- O GitHub Actions roda os dois a cada push, usando as 4 planilhas de
  Chemical Engineering de `testes/dados_sjr/`. As 108 planilhas
  completas ficam só no computador do grupo.

## Como rodar

``` r
install.packages(c("DBI", "RSQLite", "xml2", "shiny", "bslib"))
```

1.  Colocar as 108 planilhas do SJR em `dados/sjr/` e rodar
    `Rscript criar_banco.R` (monta o banco, uma vez).
2.  Abrir o site: `Rscript -e 'shiny::runApp()'` (a senha é `Unicamp`).
3.  Testes: `Rscript testes/testar.R` e `Rscript testes/testar_app.R`.
4.  Publicar: `source("publicar.R")` no RStudio, com a conta do
    shinyapps.io conectada.

Os dados (planilhas do SJR, currículos e o banco) não vão para o
repositório. O R precisa estar em UTF-8.

## Decisões assumidas

- Pedido no ano `A`: o período base é de 4 anos terminando em `A`
  (parâmetro `anos_base` em `calcular_periodo()`).
- O limite do PcD é de +1 ano sobre o período base.
- O mesmo título e ano em revistas diferentes é tratado como o mesmo
  artigo (caso real de uma revista com dois nomes cadastrados).
