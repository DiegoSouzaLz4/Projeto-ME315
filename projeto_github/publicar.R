# Publica o site no Posit Connect Cloud.
# Antes (uma vez, no Console do RStudio):  install.packages("rsconnect")  e  rsconnect::connectCloudUser()
# Depois, com o projeto aberto (projeto.Rproj):  source("publicar.R")
# A senha do site vale "Unicamp" (definida no app.R; APP_SENHA, se existir, tem prioridade).
library(rsconnect)

if (!file.exists("banco/credenciamento.sqlite")) stop("Rode criar_banco.R primeiro.")

# Só o que o site usa: nada de dados/ (108 planilhas e currículos), testes/ ou .github/
arquivos <- c("app.R", list.files(c("R", "sql", "www"), recursive = TRUE, full.names = TRUE),
              "banco/credenciamento.sqlite")
cat(sprintf("Banco: %.1f MB\n", file.size("banco/credenciamento.sqlite") / 1e6))

deployApp(appDir = ".", appFiles = arquivos, appTitle = "Credenciamento docente PPGE",
          launch.browser = TRUE)
