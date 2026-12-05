# Analysis code for the microbial inoculation and greenhouse-gas study

The scripts cover the environmental models, total greenhouse-gas response, site map, soil 16S rRNA read processing, and selected microbial community analyses. They require the original input files. The supporting tables contain summary results and cannot replace the observation-level inputs.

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

Using the project workbooks, the 24 environmental importance scores matched the environmental rows of Table S1 to two decimal places. All 96 sample-size, slope, intercept and unadjusted P-value entries in the environmental part of Table S2 matched at the precision displayed. The total-GHG one-sample t-test returned mean lnRR 0.111841 (95% CI 0.029114–0.194568, n = 136).

The random-forest script fits 1,000 trees using all supplied records for each gas and reports out-of-bag performance. The 70:30 predictive evaluation described in the manuscript requires a separate analysis for which the original code was unavailable. The display name MAT in the tables corresponds to Tavg in the analysis files. The plotting script orders solar radiation and precipitation according to the Figure 4 caption.

## Microbial community

- [16S read processing](amplicon/) covers SRA retrieval through merged QIIME 2 feature tables and representative sequences.
- [Community analyses](community/) covers network construction and stability, phylum composition, CO₂-associated LEfSe, and selected genus-level comparisons.

## Coverage

This is a partial code release. Original implementations for the soil portions of Tables S1–S2, correlation estimates in Table S4, and the single-gas subgroup and crop/soil effect-size analyses are unavailable here. The project used external tools for some figure and tree preparation. Data workbooks, per-sample metadata, and sequencing or reference files are separate inputs.

