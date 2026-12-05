# Community analyses

Run each R script in a separate output directory containing its required CSV files. Outputs are written in that directory. Dependencies vary by script and include `igraph`, `tidyverse`, `ggplot2`, `patchwork`, `RColorBrewer`, `microeco`, and `magrittr`. The project file names use CK for the control treatment (CTRL in the manuscript) and MI for microbial inoculation.

| Script | Inputs and calculation |
| --- | --- |
| `network_edges.R` | `asv_ck_genus_t.csv` and `asv_mi_genus_t.csv` are ASV-by-sample matrices with ASV IDs in column 1. Within each treatment the code ranks rows by their mean across numeric sample columns, takes up to 200, and retains Spearman correlations with absolute magnitude of at least 0.8. To rank by mean relative abundance, supply per-sample relative abundances. The script writes `CK_edge_list.csv`, `MI_edge_list.csv` and node metrics. Isolated ASVs do not appear in these edge-derived graphs. |
| `random_node_removal.R` | Uses the two edge lists to remove half the nodes at random in 100 replicates per group and compare the resulting largest-component proportions with a two-sided Welch t-test. |
| `targeted_node_removal.R` | Uses the two edge lists to remove nodes in descending order of their initial betweenness up to 80% removal and calculate natural connectivity. The horizontal coordinate is the fraction of nodes removed from each starting graph. |
| `module_hub_removal.R` | Uses the two edge lists for Louvain communities, within-module degree (Zi), participation coefficient (Pi), and 200 trials removing up to three hubs. The archived selection rule caps the 75th percentile of positive Pi at 0.62 and falls back to the highest-degree member of each module if the rule selects no hubs. The manuscript describes fixed Zi and Pi thresholds of 2.5 and 0.62. |
| `phylum_composition.R` | Reads `1ck_genus_relative_abundance.csv` and `1mi_genus_relative_abundance.csv` with ASV IDs in column 1 and seven trailing taxonomy columns, including `phylum`. It plots the 15 most abundant phyla and pools the remainder. |
| `lefse_carbon_dioxide.R` | Reads `otu_co.csv`, `sample_co.csv`, and `sequence_genus_co.csv` for a CO₂-associated cohort. ASV and sample identifiers must match across the three tables. It applies LEfSe at P < 0.05 and LDA threshold 2 using the `Group` field (CK/MI). |
| `genus_abundance.R` | For the CH₄-consuming cohort, supply `asv_ck_genus_ch_con.csv`, `asv_mi_genus_ch_con.csv`, and `sequence_genus_ch_con.csv`. For CO₂ supply `ck_co_node_genus_relative_abundance.csv` and `mi_co_node_genus_relative_abundance.csv`, with a genus field and SRR sample columns. The script tests five selected genera using unadjusted, two-sided Wilcoxon rank-sum tests on all available observations. NE marks an unavailable test. |

For example, with the network input tables in the current directory:

```sh
Rscript /path/to/code/community/network_edges.R
Rscript /path/to/code/community/random_node_removal.R
```

For the project’s available CO₂ genus inputs, *Rhizobium* had no entry in the control table. Consequently this particular script/input combination cannot estimate the two-group *Rhizobium* P value in Figure S9. Missing genus rows were not imputed.

