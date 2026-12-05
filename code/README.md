# Analysis code for the microbial inoculation and greenhouse-gas study

The scripts cover environmental models, the total greenhouse-gas response, the site map, soil 16S rRNA read processing and selected microbial community analyses. The two [supplementary workbooks](../supporting-information/analysis-workbooks/) provide soil model results and paired observations for the correlation analysis. Other inputs required by the scripts are listed below.

## Greenhouse-gas analyses

From the `code` directory, place the input workbooks in `inputs/`. Use Python 3 with `openpyxl` and R with `readxl`, `randomForest`, and `nlme`. The site map also uses `dplyr`, `ggplot2`, `sf`, `ggspatial`, `patchwork`, `rnaturalearth`, and `rnaturalearthdata`.

| Input workbook | Required content |
| --- | --- |
| `environment.xlsx` | `Sheet2` links each study ID (`number`) with a gas, Hedges' g (`G`), and eight environmental variables. Sheets `RF_CH`, `RF_CO`, and `RF_NO` contain the aligned gas-specific response and predictor columns. The preparation script checks row alignment before fitting. |
| `total.xlsx` | `Sheet1`, column AC, holds the 136 precomputed log response ratios of positive paired total greenhouse-gas emissions. |
| `sites.xlsx` | The first five columns of `Sheet1` give study ID, location, latitude, longitude, and inoculant category (A, B, F, M). |

```sh
python greenhouse-gas/prepare_environmental_inputs.py inputs/environment.xlsx results/env_mixed_data.csv
Rscript greenhouse-gas/environmental_mixed_models.R results/env_mixed_data.csv results
Rscript greenhouse-gas/environmental_random_forest.R inputs/environment.xlsx results
Rscript greenhouse-gas/plot_environmental_models.R results/rf_environment_importance.csv results/env_mixed_data.csv results/env_mixed_model_results.csv results/env_mixed_model_predictions.csv results/environmental_models.png
Rscript greenhouse-gas/total_ghg_mean.R inputs/total.xlsx results/total_ghg_mean.pdf
Rscript greenhouse-gas/study_site_map.R inputs/sites.xlsx results/study_site_map.png
```

The random-forest script reports out-of-bag performance for each gas. The study used GraphPad for the 70:30 training/test evaluation. The temperature variable is labeled `Tavg` in the analysis files and MAT in the tables.

### Environmental figure scripts for Tables S1 and S2

Use the four-sheet environmental workbook described above (`因子(4).xlsx` in the project files). The [random-forest script](greenhouse-gas/source-scripts/environmental_random_forest_figures.R) plots variable importance for Table S1. The [mixed-effects figure script](greenhouse-gas/source-scripts/environmental_lmer_figures.R) plots the environmental regressions using `lme4` and `lmerTest`. For the environmental estimates in Table S2, use [environmental_mixed_models.R](greenhouse-gas/environmental_mixed_models.R) with `nlme`.

```sh
Rscript greenhouse-gas/source-scripts/environmental_random_forest_figures.R inputs/environment.xlsx results/rf-figures
Rscript greenhouse-gas/source-scripts/environmental_lmer_figures.R inputs/environment.xlsx results/lmer-figures
```

Both figure scripts use `readxl`, `ggplot2`, `dplyr` and `patchwork`. The random-forest figures also require `randomForest` and `writexl`, and the regression plots require `lme4` and `lmerTest`.

### Soil results for Tables S1 and S2

In the [soil results workbook](../supporting-information/analysis-workbooks/soil_model_results.xlsx), `Sheet1` contains the variable importance scores for Table S1 and `Sheet2` contains the regression summaries for Table S2.

### Table S4 Pearson correlations

The [correlation workbook](../supporting-information/analysis-workbooks/pearson_correlations.xlsx) contains gas-specific observations and saved statistical output in the sheets `CH` (CH₄), `CO` (CO₂) and `NO` (N₂O). The Table S4 summary in `Sheet1!B18:M27` lists the Pearson correlation coefficient, two-sided P value and sample size for each gas and trait.

## Microbial community

- [16S read processing](amplicon/) covers SRA retrieval through merged QIIME 2 feature tables and representative sequences.
- [Community analyses](community/) covers network construction and stability, phylum composition, CO₂-associated LEfSe, and selected genus-level comparisons.
