# =============================================================================
# SCRIPT PRINCIPAL - CÁLCULO DE TODAS AS AMCs
# =============================================================================
# Este script calcula todas as Áreas Mínimas Comparáveis (AMCs) entre os anos
# censitários especificados: 1872, 1900, 1910, 1950, 1960, 1970, 1980, 1990, 2010, 2024
#
# Autor: Sistema AMC
# Data: 2026-02-26
# =============================================================================

# Carregar funções
source("codigo/amc_funcoes.R")

# -----------------------------------------------------------------------------
# CONFIGURAÇÕES
# -----------------------------------------------------------------------------

# Anos a serem considerados para os cruzamentos
anos <- c(1872, 1900, 1910, 1950, 1960, 1970, 1980, 1990, 2010, 2024)

# Parâmetros de cálculo
limiar_sobreposicao <- 0.15  # 15% de área mínima para considerar sobreposição
simplified <- FALSE           # Usar geometrias completas (mais preciso)
diretorio_raiz <- "resultados_amc"  # Diretório onde serão salvos os resultados

# -----------------------------------------------------------------------------
# CÁLCULO DE TODAS AS AMCs
# -----------------------------------------------------------------------------

cat("\n")
cat("#######################################################################\n")
cat("##                                                                   ##\n")
cat("##  CÁLCULO DE ÁREAS MÍNIMAS COMPARÁVEIS (AMCs)                     ##\n")
cat("##  Cruzamentos entre anos censitários brasileiros                  ##\n")
cat("##                                                                   ##\n")
cat("#######################################################################\n")
cat("\n")
cat("Configurações:\n")
cat("  - Anos considerados:", paste(anos, collapse = ", "), "\n")
cat("  - Limiar de sobreposição:", limiar_sobreposicao * 100, "%\n")
cat("  - Geometrias simplificadas:", simplified, "\n")
cat("  - Diretório de saída:", diretorio_raiz, "\n")
cat("\n")
cat("Iniciando processamento em:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n")
cat("\n")

# Calcular matriz completa de AMCs (todos os cruzamentos)
resultados <- calcular_matriz_amcs(
  anos_base = anos,
  anos_final = anos,
  limiar_sobreposicao = limiar_sobreposicao,
  simplified = simplified,
  diretorio_raiz = diretorio_raiz
)

cat("\n")
cat("#######################################################################\n")
cat("##                                                                   ##\n")
cat("##  PROCESSAMENTO FINALIZADO                                        ##\n")
cat("##                                                                   ##\n")
cat("#######################################################################\n")
cat("\n")
cat("Finalizado em:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n")
cat("\n")
cat("Resultados disponíveis em:", normalizePath(diretorio_raiz, mustWork = FALSE), "\n")
cat("\n")
cat("Para cada cruzamento de anos, foram gerados 3 arquivos:\n")
cat("  1. dicionario_base_[ANO_BASE]_[ANO_FINAL].csv\n")
cat("  2. dicionario_final_[ANO_BASE]_[ANO_FINAL].csv\n")
cat("  3. amc_resumo_[ANO_BASE]_[ANO_FINAL].csv\n")
cat("\n")
cat("Estrutura de diretórios:\n")
cat("  resultados_amc/\n")
cat("    ├── AMC_1872-1872/\n")
cat("    ├── AMC_1872-1900/\n")
cat("    ├── AMC_1872-1910/\n")
cat("    ├── ...\n")
cat("    └── AMC_2024-2024/\n")
cat("\n")
