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

Using the project workbooks, the 24 environmental importance scores matched the environmental rows of Table S1 to two decimal places. All 96 sample-size, slope, intercept and unadjusted P-value entries in the environmental part of Table S2 matched at the precision displayed. The total-GHG one-sample t-test returned mean lnRR 0.111841 (95% CI 0.029114–0.194568, n = 136).

The random-forest script fits 1,000 trees using all supplied records for each gas and reports out-of-bag performance. The 70:30 predictive evaluation described in the manuscript requires a separate analysis for which the original code was unavailable. The display name MAT in the tables corresponds to Tavg in the analysis files. The plotting script orders solar radiation and precipitation according to the Figure 4 caption.

### Environmental figure scripts for Tables S1 and S2

The project scripts [for random forests](greenhouse-gas/source-scripts/environmental_random_forest_figures.R) and [for mixed-effects models](greenhouse-gas/source-scripts/environmental_lmer_figures.R) take an input workbook and an output directory as command-line arguments. Their original project filenames were `RANDOM_RF_3GASES(1).R` and `LME4_24plots(1).R`. Use the four-sheet environmental workbook described above (project filename `因子(4).xlsx`). The environmental input workbook must be supplied separately.

```sh
Rscript greenhouse-gas/source-scripts/environmental_random_forest_figures.R inputs/environment.xlsx results/rf-figures
Rscript greenhouse-gas/source-scripts/environmental_lmer_figures.R inputs/environment.xlsx results/lmer-figures
```

For the figure scripts, install `readxl`, `ggplot2`, `dplyr` and `patchwork`, plus `randomForest` and `writexl` for the random forest or `lme4` and `lmerTest` for the mixed-effects models. The latter script fits 24 study-level random-intercept models by REML and uses Satterthwaite degrees of freedom for slope tests. On the project workbook, all 24 random-forest importance scores agree with the Table S1 environmental results. The mixed-effects figure script agrees with Table S2 for all 24 sample sizes and slopes at the displayed precision, but 19 of its 24 P values differ. For example, the CH₄–VPD slope test gives P = 0.0557 with `lmerTest` and P = 0.031 in Table S2. Use the `nlme` workflow above to reproduce the values in the supplementary table.

### Soil results for Tables S1 and S2

The [soil results workbook](../supporting-information/analysis-workbooks/soil_model_results.xlsx) preserves the saved importance scores in `Sheet1` and the regression summaries in `Sheet2`. The 36 soil importance entries in Table S1 and 144 soil regression entries in Table S2 (including NA entries) match the corresponding workbook values at the precision shown in the tables. The scripts that originally fitted the soil models have not been located.

### Table S4 Pearson correlations

The [correlation workbook](../supporting-information/analysis-workbooks/pearson_correlations.xlsx) contains gas-specific observations and saved correlation output in `CH` (CH₄), `CO` (CO₂) and `NO` (N₂O). The formatted summary is in `Sheet1!B18:M27`. For each gas and trait, select rows with numeric values for both variables and calculate Pearson's correlation on those pairs.

The stored summary agrees with Table S4 for all 30 gas–trait combinations. Checking the paired data gives the displayed correlation, two-sided P value and sample size for 23 combinations; a further six have no pairs in either source. One combination needs clarification.

**CO₂ and water-use efficiency (WUE).** Table S4 and the workbook summary report `n = 0`. In the `CO` sheet, columns C (CO₂) and U (WUE) contain 23 numeric pairs (`r = −0.0822`); the WUE cells in the saved statistical output (`AS3:AS5`) are blank. The two-sided P value from those 23 pairs is 0.7091. The workbook does not document a selection rule that explains the difference.

## Microbial community

- [16S read processing](amplicon/) covers SRA retrieval through merged QIIME 2 feature tables and representative sequences.
- [Community analyses](community/) covers network construction and stability, phylum composition, CO₂-associated LEfSe, and selected genus-level comparisons.

## Coverage

The archived workbooks document the soil analyses and Table S4. The original scripts for fitting the soil models, computing the S4 correlations and running the single-gas subgroup and crop/soil effect-size analyses were not located. Some figures and trees were prepared using external tools. Input files for the environmental models, per-sample metadata and sequencing reference files are required as separate inputs.
