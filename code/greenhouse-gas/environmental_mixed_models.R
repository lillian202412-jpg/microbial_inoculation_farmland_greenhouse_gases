options(stringsAsFactors = FALSE)
suppressPackageStartupMessages(library(nlme))

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Usage: Rscript environmental_mixed_models.R INPUT_CSV OUTPUT_DIRECTORY")
input_file <- args[1]
dir.create(args[2], recursive = TRUE, showWarnings = FALSE)
output_stats <- file.path(args[2], "env_mixed_model_results.csv")
output_predictions <- file.path(args[2], "env_mixed_model_predictions.csv")

dat <- read.csv(input_file, check.names = FALSE, fileEncoding = "UTF-8-BOM")
dat$study <- factor(dat$study)
variables <- c("Elev", "Tavg", "Prec", "VPD", "SWS", "SR", "PET", "P_PET")
gases <- c("CH4", "CO2", "N2O")

stats_rows <- list()
prediction_rows <- list()
counter <- 1

for (gas_name in gases) {
  gas_data <- dat[dat$gas == gas_name, ]
  gas_data$study <- droplevels(gas_data$study)
  for (variable_name in variables) {
    model_data <- data.frame(
      response = gas_data$response,
      predictor = gas_data[[variable_name]],
      study = gas_data$study
    )
    fit <- lme(
      response ~ predictor,
      random = ~1 | study,
      data = model_data,
      method = "REML",
      control = lmeControl(opt = "optim", maxIter = 200, msMaxIter = 200, returnObject = TRUE)
    )
    tt <- summary(fit)$tTable
    vc <- VarCorr(fit)
    random_sd <- as.numeric(vc[1, "StdDev"])
    residual_sd <- as.numeric(vc[2, "StdDev"])
    slope <- unname(tt["predictor", "Value"])
    slope_se <- unname(tt["predictor", "Std.Error"])
    slope_df <- unname(tt["predictor", "DF"])
    slope_t <- unname(tt["predictor", "t-value"])
    slope_p <- unname(tt["predictor", "p-value"])
    intercept <- unname(tt["(Intercept)", "Value"])
    critical <- qt(0.975, df = slope_df)
    stats_rows[[counter]] <- data.frame(
      Gas = gas_name,
      Variable = variable_name,
      N = nrow(model_data),
      StudyCount = nlevels(model_data$study),
      Estimate = slope,
      SE = slope_se,
      DF = slope_df,
      T_value = slope_t,
      P_value = slope_p,
      CI95_low = slope - critical * slope_se,
      CI95_high = slope + critical * slope_se,
      Intercept = intercept,
      RandomInterceptSD = random_sd,
      ResidualSD = residual_sd
    )

    x_grid <- seq(min(model_data$predictor), max(model_data$predictor), length.out = 200)
    design <- cbind(1, x_grid)
    covariance <- vcov(fit)
    fixed <- fixed.effects(fit)
    fitted <- as.vector(design %*% fixed)
    fitted_se <- sqrt(diag(design %*% covariance %*% t(design)))
    prediction_rows[[counter]] <- data.frame(
      Gas = gas_name,
      Variable = variable_name,
      predictor = x_grid,
      fit = fitted,
      lower = fitted - 1.96 * fitted_se,
      upper = fitted + 1.96 * fitted_se
    )
    counter <- counter + 1
  }
}

stats <- do.call(rbind, stats_rows)
stats$P_BH_all24 <- p.adjust(stats$P_value, method = "BH")
stats$P_BH_within_gas <- ave(stats$P_value, stats$Gas, FUN = function(x) p.adjust(x, method = "BH"))
predictions <- do.call(rbind, prediction_rows)
write.csv(stats, output_stats, row.names = FALSE, fileEncoding = "UTF-8")
write.csv(predictions, output_predictions, row.names = FALSE, fileEncoding = "UTF-8")
print(stats, digits = 8)
