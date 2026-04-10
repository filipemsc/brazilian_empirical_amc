# =============================================================================
# EXEMPLOS DE USO - AMCs
# =============================================================================
# Este arquivo contém exemplos de como usar as funções para calcular AMCs
# =============================================================================

# Carregar funções
source("codigo/amc_funcoes.R")

# -----------------------------------------------------------------------------
# EXEMPLO 1: Calcular AMC entre dois anos específicos
# -----------------------------------------------------------------------------

resultado_1960_2010 <- criar_amc(
  ano_base = 1960,
  ano_final = 2010,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_saida = "exemplos/AMC_1960-2010"
)

# Ver resumo
print(resultado_1960_2010$amc_summary)

# -----------------------------------------------------------------------------
# EXEMPLO 2: Calcular AMC 1872-2010
# -----------------------------------------------------------------------------

resultado_1872_2010 <- criar_amc(
  ano_base = 1872,
  ano_final = 2010,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_saida = "exemplos/AMC_1872-2010"
)

# -----------------------------------------------------------------------------
# EXEMPLO 3: Calcular múltiplas AMCs
# -----------------------------------------------------------------------------

# Definir anos de interesse
anos_interesse <- c(1960, 1970, 1980, 1991, 2000, 2010)

# Calcular todas as combinações
resultados <- calcular_matriz_amcs(
  anos_base = anos_interesse,
  anos_final = anos_interesse,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_raiz = "exemplos/matriz_amc"
)

# -----------------------------------------------------------------------------
# EXEMPLO 4: Análise dos resultados
# -----------------------------------------------------------------------------

library(dplyr)
library(ggplot2)

# Verificar tipos de mudanças territoriais
tabela_tipos <- resultado_1960_2010$amc_summary |>
  count(tipo) |>
  arrange(desc(n))

print(tabela_tipos)

# AMCs com mais desmembramentos
desmembramentos <- resultado_1960_2010$amc_summary |>
  filter(tipo == "desmembramento") |>
  arrange(desc(n_final))

print(head(desmembramentos, 10))

# -----------------------------------------------------------------------------
# EXEMPLO 5: Visualização (se tiver ggplot2 e geobr carregados)
# -----------------------------------------------------------------------------

# Carregar municípios
mun1960 <- geobr::read_municipality(year = 1960)
mun2010 <- geobr::read_municipality(year = 2010)

# Juntar com AMCs
mun1960_amc <- mun1960 |>
  left_join(
    resultado_1960_2010$dicionario_base,
    by = c("code_muni" = "code_muni_base")
  )

mun2010_amc <- mun2010 |>
  left_join(
    resultado_1960_2010$dicionario_final,
    by = c("code_muni" = "code_muni_final")
  )

# Visualizar um estado (ex: Paraíba - PB)
mun1960_amc |>
  filter(abbrev_state == "PB") |>
  ggplot() +
  geom_sf(aes(fill = id_amc)) +
  theme_minimal() +
  theme(legend.position = "none") +
  labs(title = "AMCs na Paraíba - 1960")

mun2010_amc |>
  filter(abbrev_state == "PB") |>
  ggplot() +
  geom_sf(aes(fill = id_amc)) +
  theme_minimal() +
  theme(legend.position = "none") +
  labs(title = "AMCs na Paraíba - 2010")
