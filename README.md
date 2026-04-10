# Áreas Mínimas Comparáveis (AMCs) - Brasil

Este repositório contém código para calcular Áreas Mínimas Comparáveis (AMCs) entre diferentes anos censitários brasileiros.

## O que são AMCs?

As Áreas Mínimas Comparáveis são unidades territoriais que permitem comparar dados entre diferentes anos censitários, mesmo quando houve mudanças nos limites municipais (emancipações, fusões, desmembramentos, etc.).

## Estrutura do Repositório

```
amc/
├── codigo/
│   ├── amc_funcoes.R           # Funções para cálculo das AMCs
│   ├── calcular_todas_amcs.R   # Script principal (calcula todas as combinações)
│   └── teste_amc.R             # Script de teste/visualização
├── resultados_amc/             # Pasta onde os resultados serão salvos
│   ├── AMC_1872-1872/
│   ├── AMC_1872-1900/
│   ├── AMC_1872-1910/
│   └── ...
├── _archive/                   # Arquivos antigos (não usar)
└── README.md                   # Este arquivo
```

## Como Usar

### 1. Instalar Dependências

```r
install.packages(c("geobr", "sf", "igraph", "dplyr", "fs"))
```

### 2. Calcular Todas as AMCs

```r
# Executar o script principal
source("codigo/calcular_todas_amcs.R")
```

Este script irá:
- Calcular AMCs para todos os cruzamentos entre os anos: 1872, 1900, 1910, 1950, 1960, 1970, 1980, 1990, 2010, 2024
- Criar uma pasta para cada combinação de anos
- Salvar 3 arquivos CSV em cada pasta

### 3. Calcular AMC Específica

```r
# Carregar funções
source("codigo/amc_funcoes.R")

# Calcular AMC entre dois anos específicos
resultado <- criar_amc(
  ano_base = 1960,
  ano_final = 2010,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_saida = "resultados_amc/AMC_1960-2010"
)
```

## Arquivos Gerados

Para cada cruzamento de anos (ex: 1960-2010), são gerados 3 arquivos:

### 1. `dicionario_base_[ANO_BASE]_[ANO_FINAL].csv`
Relaciona cada município do ano base à sua AMC.

| Coluna | Descrição |
|--------|-----------|
| `code_muni_base` | Código IBGE do município no ano base |
| `id_amc` | Identificador da AMC |

### 2. `dicionario_final_[ANO_BASE]_[ANO_FINAL].csv`
Relaciona cada município do ano final à sua AMC.

| Coluna | Descrição |
|--------|-----------|
| `code_muni_final` | Código IBGE do município no ano final |
| `id_amc` | Identificador da AMC |

### 3. `amc_resumo_[ANO_BASE]_[ANO_FINAL].csv`
Resumo de cada AMC criada.

| Coluna | Descrição |
|--------|-----------|
| `id_amc` | Identificador da AMC |
| `n_base` | Número de municípios do ano base na AMC |
| `n_final` | Número de municípios do ano final na AMC |
| `munis_base` | Códigos dos municípios do ano base (separados por `;`) |
| `munis_final` | Códigos dos municípios do ano final (separados por `;`) |
| `tipo` | Tipo de mudança: `estavel`, `desmembramento`, `fusao`, ou `complexo` |

## Tipos de AMC

- **Estável (1:1)**: Município não mudou entre os anos
- **Desmembramento (1:N)**: Um município do ano base foi dividido em N municípios no ano final
- **Fusão (N:1)**: N municípios do ano base foram fundidos em 1 município no ano final
- **Complexo (N:M)**: Mudanças territoriais complexas envolvendo múltiplos municípios

## Parâmetros Importantes

### `limiar_sobreposicao`
- **Padrão**: 0.15 (15%)
- Define a porcentagem mínima de sobreposição territorial para considerar que dois municípios fazem parte da mesma AMC
- Valores menores capturam mudanças menores, mas podem criar slivers (artefatos de borda)
- Valores maiores são mais conservadores

### `simplified`
- **Padrão**: FALSE
- `TRUE`: Usa geometrias simplificadas (mais rápido, menos preciso)
- `FALSE`: Usa geometrias completas (mais lento, mais preciso)

## Funções Disponíveis

### `criar_amc()`
Calcula AMC entre dois anos específicos.

```r
criar_amc(
  ano_base = 1960,
  ano_final = 2010,
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_saida = NULL
)
```

### `calcular_matriz_amcs()`
Calcula AMCs para múltiplas combinações de anos.

```r
calcular_matriz_amcs(
  anos_base = c(1960, 1970, 1980),
  anos_final = c(2000, 2010),
  limiar_sobreposicao = 0.15,
  simplified = FALSE,
  diretorio_raiz = "resultados_amc"
)
```

## Exemplo de Uso

```r
# Carregar funções
source("codigo/amc_funcoes.R")

# Carregar bibliotecas
library(dplyr)
library(geobr)

# Calcular AMC 1960-2010
resultado <- criar_amc(
  ano_base = 1960,
  ano_final = 2010,
  limiar_sobreposicao = 0.15
)

# Ver resumo
print(resultado$amc_summary)

# Filtrar AMCs com desmembramentos
desmembramentos <- resultado$amc_summary |>
  filter(tipo == "desmembramento")

# Carregar municípios e juntar com AMCs
mun2010 <- read_municipality(year = 2010)
mun2010_amc <- mun2010 |>
  left_join(resultado$dicionario_final, by = c("code_muni" = "code_muni_final"))
```

## Metodologia

1. **Download das malhas**: Utiliza o pacote `geobr` para baixar malhas municipais
2. **Validação geométrica**: Corrige geometrias inválidas
3. **Projeção**: Converte para sistema de coordenadas métrico (SIRGAS 2000 / Brazil Polyconic)
4. **Interseção territorial**: Calcula sobreposições entre municípios dos dois anos
5. **Filtragem**: Remove slivers (artefatos de borda) usando limiar de sobreposição
6. **Grafo bipartido**: Cria grafo conectando municípios que se sobrepõem
7. **Componentes conexas**: Identifica AMCs através de componentes conexas do grafo

## Requisitos

- R >= 4.0
- Pacotes: geobr, sf, igraph, dplyr, fs
- Conexão com internet (para download das malhas)
- Espaço em disco para cache do geobr

## Tempo de Processamento

O tempo de processamento varia conforme:
- Quantidade de municípios nos anos escolhidos
- Complexidade das geometrias
- Uso de geometrias simplificadas ou completas
- Hardware disponível

**Estimativas**:
- 1960 → 2010: ~5-15 minutos
- 1872 → 2010: ~10-30 minutos
- Matriz completa (100 combinações): ~8-24 horas

## Créditos

- Dados: IBGE via pacote `geobr`
- Metodologia: Baseada em análise de grafos bipartidos

## Licença

Este projeto é de domínio público e pode ser usado livremente.
