# =============================================================================
# AMC - Áreas Mínimas Comparáveis
# Arquivo de Funções
# =============================================================================
# Este arquivo contém todas as funções necessárias para criar AMCs entre
# diferentes anos censitários brasileiros.
# =============================================================================

library(geobr)
library(sf)
library(igraph)
library(dplyr)
library(fs)

#' Cria Áreas Mínimas Comparáveis entre dois anos censitários
#'
#' @param ano_base  Ano inicial (ex: 1960). Deve ser um ano disponível em geobr.
#' @param ano_final Ano final   (ex: 2010). Deve ser um ano disponível em geobr.
#' @param limiar_sobreposicao Fração mínima da área do menor polígono envolvido
#'        para considerar a sobreposição como "relevante" (default = 0.01, i.e. 1%).
#'        Isso elimina artefatos de borda (slivers).
#' @param simplified Usar geometrias simplificadas do geobr (mais rápido).
#' @param diretorio_saida Diretório onde os arquivos serão salvos. Se NULL, não salva.
#'
#' @return Lista com:
#'   - \code{dicionario_base}:  data.frame com colunas (code_muni_base, id_amc)
#'   - \code{dicionario_final}: data.frame com colunas (code_muni_final, id_amc)
#'   - \code{amc_summary}:      data.frame resumo (id_amc, n_base, n_final,
#'                               munis_base, munis_final)
#'   - \code{n_amc}:            número total de AMCs criadas
#'   - \code{sobreposicoes}:    data.frame com todas as sobreposições relevantes
criar_amc <- function(
  ano_base = 1960,
  ano_final = 2010,
  limiar_sobreposicao = 0.01,
  simplified = FALSE,
  diretorio_saida = NULL
) {
  cat("=== Construção de AMCs:", ano_base, "↔", ano_final, "===\n\n")

  # ---------------------------------------------------------------------------
  # 1. Baixar malhas municipais
  # ---------------------------------------------------------------------------
  cat("[1/5] Baixando municípios do ano", ano_base, "...\n")
  munis_base <- geobr::read_municipality(
    year = ano_base,
    simplified = simplified
  )
  munis_base <- sf::st_make_valid(munis_base)

  cat("[1/5] Baixando municípios do ano", ano_final, "...\n")
  munis_final <- geobr::read_municipality(
    year = ano_final,
    simplified = simplified
  )
  munis_final <- sf::st_make_valid(munis_final)

  # Garantir mesmo CRS (projetar para métrico para cálculo de área)
  crs_planar <- 5880 # SIRGAS 2000 / Brazil Polyconic — adequado para todo o Brasil
  munis_base <- sf::st_transform(munis_base, crs_planar)
  munis_final <- sf::st_transform(munis_final, crs_planar)

  cat("   Municípios no ano base :", nrow(munis_base), "\n")
  cat("   Municípios no ano final:", nrow(munis_final), "\n\n")

  # ---------------------------------------------------------------------------
  # 2. Identificadores padronizados
  # ---------------------------------------------------------------------------
  # geobr pode retornar code_muni ou code_muni_ dependendo da versão/ano.
  # Normalizamos para character.
  id_col_base <- intersect(c("code_muni", "code_muni_"), names(munis_base))[1]
  id_col_final <- intersect(c("code_muni", "code_muni_"), names(munis_final))[1]

  if (is.na(id_col_base) || is.na(id_col_final)) {
    stop(
      "Não foi possível identificar a coluna de código do município. ",
      "Verifique os nomes das colunas nos dados do geobr."
    )
  }

  munis_base$id_base <- paste0("B_", munis_base[[id_col_base]])
  munis_final$id_final <- paste0("F_", munis_final[[id_col_final]])

  # Áreas de cada município
  munis_base$area_base <- as.numeric(sf::st_area(munis_base))
  munis_final$area_final <- as.numeric(sf::st_area(munis_final))

  # ---------------------------------------------------------------------------
  # 3. Interseção geométrica (pairwise)
  # ---------------------------------------------------------------------------
  cat("[2/5] Calculando interseções territoriais (pode demorar)...\n")

  inter <- sf::st_intersection(
    munis_base |> select(id_base, area_base),
    munis_final |> select(id_final, area_final)
  )

  # Manter apenas geometrias com área > 0 (descartar pontos/linhas de borda)
  inter <- inter[
    sf::st_geometry_type(inter) %in%
      c("POLYGON", "MULTIPOLYGON", "GEOMETRYCOLLECTION"),
  ]
  inter$area_inter <- as.numeric(sf::st_area(inter))
  inter <- inter[inter$area_inter > 0, ]

  cat("   Interseções brutas encontradas:", nrow(inter), "\n")

  # ---------------------------------------------------------------------------
  # 4. Filtrar sobreposições relevantes (eliminar slivers)
  # ---------------------------------------------------------------------------
  cat(
    "[3/5] Filtrando sobreposições relevantes (limiar =",
    limiar_sobreposicao * 100,
    "%)...\n"
  )

  # Sobreposição é relevante se representar ao menos `limiar` da área de
  # QUALQUER UM dos dois municípios envolvidos.
  inter$frac_base <- inter$area_inter / inter$area_base
  inter$frac_final <- inter$area_inter / inter$area_final

  inter_rel <- inter[
    inter$frac_base >= limiar_sobreposicao |
      inter$frac_final >= limiar_sobreposicao,
  ]

  cat("   Sobreposições relevantes:", nrow(inter_rel), "\n\n")

  if (nrow(inter_rel) == 0) {
    stop(
      "Nenhuma sobreposição relevante encontrada. ",
      "Verifique os anos e o limiar escolhido."
    )
  }

  # ---------------------------------------------------------------------------
  # 5. Grafo bipartido → componentes conexas
  # ---------------------------------------------------------------------------
  cat("[4/5] Construindo grafo bipartido e extraindo componentes conexas...\n")

  # Lista de arestas: cada sobreposição relevante liga um município-base
  # a um município-final
  edgelist <- sf::st_drop_geometry(inter_rel) |>
    select(id_base, id_final) |>
    distinct()

  # Vértices = todos os municípios (incluindo possíveis isolados)
  vertices_base <- data.frame(
    name = unique(munis_base$id_base),
    type = TRUE, # "base" partition
    stringsAsFactors = FALSE
  )
  vertices_final <- data.frame(
    name = unique(munis_final$id_final),
    type = FALSE, # "final" partition
    stringsAsFactors = FALSE
  )
  vertices <- rbind(vertices_base, vertices_final)

  g <- igraph::graph_from_data_frame(
    edgelist,
    directed = FALSE,
    vertices = vertices
  )

  comp <- igraph::components(g)

  cat("   Vértices no grafo:", igraph::vcount(g), "\n")
  cat("   Arestas no grafo :", igraph::ecount(g), "\n")
  cat("   Componentes conexas (AMCs):", comp$no, "\n\n")

  # ---------------------------------------------------------------------------
  # 6. Montar dicionários
  # ---------------------------------------------------------------------------
  cat("[5/5] Montando dicionários de correspondência...\n")

  membership <- data.frame(
    name = names(comp$membership),
    id_amc = paste0("AMC_", sprintf("%05d", comp$membership)),
    stringsAsFactors = FALSE
  )

  # Separar base e final
  dict_base <- membership[grepl("^B_", membership$name), ]
  dict_base$code_muni_base <- sub("^B_", "", dict_base$name)
  dict_base <- dict_base[, c("code_muni_base", "id_amc")]

  dict_final <- membership[grepl("^F_", membership$name), ]
  dict_final$code_muni_final <- sub("^F_", "", dict_final$name)
  dict_final <- dict_final[, c("code_muni_final", "id_amc")]

  # Resumo por AMC
  amc_summary <- merge(
    dict_base |>
      group_by(id_amc) |>
      summarise(
        n_base = n(),
        munis_base = paste(code_muni_base, collapse = "; "),
        .groups = "drop"
      ),
    dict_final |>
      group_by(id_amc) |>
      summarise(
        n_final = n(),
        munis_final = paste(code_muni_final, collapse = "; "),
        .groups = "drop"
      ),
    by = "id_amc",
    all = TRUE
  )

  # AMCs que contêm apenas 1 município em cada ano → município não mudou
  amc_summary$tipo <- with(
    amc_summary,
    ifelse(
      n_base == 1 & n_final == 1,
      "estavel",
      ifelse(
        n_base == 1 & n_final > 1,
        "desmembramento",
        ifelse(n_base > 1 & n_final == 1, "fusao", "complexo")
      )
    )
  )

  cat("\n=== Resumo das AMCs ===\n")
  cat("Total de AMCs:", nrow(amc_summary), "\n")
  cat(
    "  Estáveis (1:1)       :",
    sum(amc_summary$tipo == "estavel", na.rm = TRUE),
    "\n"
  )
  cat(
    "  Desmembramentos (1:N):",
    sum(amc_summary$tipo == "desmembramento", na.rm = TRUE),
    "\n"
  )
  cat(
    "  Fusões (N:1)         :",
    sum(amc_summary$tipo == "fusao", na.rm = TRUE),
    "\n"
  )
  cat(
    "  Complexas (N:M)      :",
    sum(amc_summary$tipo == "complexo", na.rm = TRUE),
    "\n"
  )

  # Tabela de sobreposições (sem geometria) para inspeção
  sobrepos_df <- sf::st_drop_geometry(inter_rel) |>
    select(id_base, id_final, area_inter, frac_base, frac_final) |>
    mutate(
      code_muni_base = sub("^B_", "", id_base),
      code_muni_final = sub("^F_", "", id_final)
    ) |>
    select(code_muni_base, code_muni_final, area_inter, frac_base, frac_final)

  resultado <- list(
    dicionario_base = dict_base,
    dicionario_final = dict_final,
    amc_summary = amc_summary,
    n_amc = nrow(amc_summary),
    sobreposicoes = sobrepos_df
  )

  # ---------------------------------------------------------------------------
  # 7. Salvar arquivos (se diretório especificado)
  # ---------------------------------------------------------------------------
  if (!is.null(diretorio_saida)) {
    cat("\n[Salvando] Criando diretório e salvando arquivos...\n")
    fs::dir_create(diretorio_saida)

    write.csv(
      resultado$dicionario_base,
      file.path(diretorio_saida, paste0("dicionario_base_", ano_base, "_", ano_final, ".csv")),
      row.names = FALSE
    )

    write.csv(
      resultado$dicionario_final,
      file.path(diretorio_saida, paste0("dicionario_final_", ano_base, "_", ano_final, ".csv")),
      row.names = FALSE
    )

    write.csv(
      resultado$amc_summary,
      file.path(diretorio_saida, paste0("amc_resumo_", ano_base, "_", ano_final, ".csv")),
      row.names = FALSE
    )

    cat("   Arquivos salvos em:", diretorio_saida, "\n")
  }

  cat("\nConcluído!\n")
  return(resultado)
}


#' Calcula AMC para uma matriz de cruzamentos de anos
#'
#' @param anos_base Vetor com os anos base
#' @param anos_final Vetor com os anos finais
#' @param limiar_sobreposicao Limiar de sobreposição (default 0.15)
#' @param simplified Usar geometrias simplificadas (default FALSE)
#' @param diretorio_raiz Diretório raiz onde as pastas serão criadas
#'
#' @return Lista com todos os resultados das AMCs criadas
calcular_matriz_amcs <- function(
  anos_base,
  anos_final,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_raiz = "resultados"
) {
  resultados <- list()
  total_combinacoes <- length(anos_base) * length(anos_final)
  contador <- 0

  cat("\n")
  cat("===============================================================\n")
  cat("  CALCULANDO MATRIZ DE AMCs\n")
  cat("===============================================================\n")
  cat("Anos base :", paste(anos_base, collapse = ", "), "\n")
  cat("Anos final:", paste(anos_final, collapse = ", "), "\n")
  cat("Total de combinações:", total_combinacoes, "\n")
  cat("Limiar de sobreposição:", limiar_sobreposicao * 100, "%\n")
  cat("===============================================================\n\n")

  for (ano_base in anos_base) {
    for (ano_final in anos_final) {
      # Pular se ano_base não for estritamente menor que ano_final
      if (ano_base >= ano_final) {
        next
      }

      contador <- contador + 1

      cat("\n")
      cat("---------------------------------------------------------------\n")
      cat(sprintf(
        "Processando combinação %d/%d: %d → %d\n",
        contador, total_combinacoes, ano_base, ano_final
      ))
      cat("---------------------------------------------------------------\n")

      # Nome do diretório de saída
      nome_dir <- paste0("AMC_", ano_base, "-", ano_final)
      caminho_dir <- file.path(diretorio_raiz, nome_dir)

      # Executar cálculo
      tryCatch(
        {
          resultado <- criar_amc(
            ano_base = ano_base,
            ano_final = ano_final,
            limiar_sobreposicao = limiar_sobreposicao,
            simplified = simplified,
            diretorio_saida = caminho_dir
          )

          # Armazenar resultado
          chave <- paste0(ano_base, "_", ano_final)
          resultados[[chave]] <- resultado

          cat(sprintf("\n✓ AMC %d → %d concluída com sucesso!\n", ano_base, ano_final))
        },
        error = function(e) {
          cat(sprintf("\n✗ ERRO ao processar AMC %d → %d:\n", ano_base, ano_final))
          cat("  Mensagem:", conditionMessage(e), "\n")
          resultados[[paste0(ano_base, "_", ano_final)]] <- NULL
        }
      )
    }
  }

  cat("\n")
  cat("===============================================================\n")
  cat("  PROCESSAMENTO CONCLUÍDO\n")
  cat("===============================================================\n")
  cat("AMCs calculadas com sucesso:", length(resultados), "/", total_combinacoes, "\n")
  cat("Resultados salvos em:", normalizePath(diretorio_raiz, mustWork = FALSE), "\n")
  cat("===============================================================\n\n")

  return(invisible(resultados))
}
