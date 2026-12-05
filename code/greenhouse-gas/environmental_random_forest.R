# Environmental component of the three random-forest models. Run one model per gas.
library(randomForest)
library(readxl)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Usage: Rscript environmental_random_forest.R WORKBOOK OUTPUT_DIRECTORY")
file_path <- args[1]
output_dir <- args[2]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
analysis_specs <- list(
  list(
    sheet = "RF_CH", target = "CH", gas = "CH4", facet = "CH[4]",
    color = "#A81778", seed = 123
  ),
  list(
    sheet = "RF_CO", target = "CO", gas = "CO2", facet = "CO[2]",
    color = "#86AEA9", seed = 123
  ),
  list(
    sheet = "RF_NO", target = "NO", gas = "N2O", facet = "N[2]*O",
    color = "#EF3B33", seed = 123
  )
)

expected_sheets <- vapply(analysis_specs, function(x) x$sheet, character(1))
actual_sheets <- excel_sheets(file_path)
missing_sheets <- setdiff(expected_sheets, actual_sheets)

if (length(missing_sheets) > 0) {
  stop("Excel 中缺少工作表：", paste(missing_sheets, collapse = "，"))
}

# 图中使用简洁名称；Excel结果保留完整原始列名
short_names <- c(
  "海拔_GloElev_30as (m)" = "Elev",
  "平均气温_TerraClimate (°C)" = "Tavg",
  "累计降水量 (mm)" = "Prec",
  "平均VPD (kPa)" = "VPD",
  "平均土壤储水量 (mm)" = "SWS",
  "平均太阳辐射 (W/m²)" = "SR",
  "累计PET (mm)" = "PET",
  "试验期P/PET比" = "P/PET"
)

# ---------- 2. 单个工作表的随机森林分析函数 ----------
run_one_rf <- function(spec) {
  raw_data <- read_excel(file_path, sheet = spec$sheet)
  names(raw_data) <- trimws(names(raw_data))

  if (!spec$target %in% names(raw_data)) {
    stop(spec$sheet, " 中未找到因变量列：", spec$target)
  }

  # 除因变量外，其余列全部作为环境因子
  predictor_cols <- setdiff(names(raw_data), spec$target)

  if (length(predictor_cols) != 8) {
    stop(
      spec$sheet, " 预期有8个环境因子，实际找到 ",
      length(predictor_cols), " 个：\n",
      paste(predictor_cols, collapse = "，")
    )
  }

  df <- as.data.frame(raw_data[c(spec$target, predictor_cols)])

  # 保证因变量和自变量全部为数值
  for (nm in names(df)) {
    if (!is.numeric(df[[nm]])) {
      df[[nm]] <- suppressWarnings(as.numeric(df[[nm]]))
    }
  }

  nonfinite_counts <- vapply(
    df,
    function(x) sum(is.na(x) | !is.finite(x)),
    integer(1)
  )

  if (any(nonfinite_counts > 0)) {
    problem_text <- paste(
      names(nonfinite_counts)[nonfinite_counts > 0],
      nonfinite_counts[nonfinite_counts > 0],
      sep = "=",
      collapse = "，"
    )
    stop(spec$sheet, " 中以下列含缺失值或非数值：", problem_text)
  }

  zero_variance <- predictor_cols[
    vapply(df[predictor_cols], function(x) length(unique(x)) <= 1, logical(1))
  ]

  if (length(zero_variance) > 0) {
    stop(
      spec$sheet, " 中以下环境因子没有变化：",
      paste(zero_variance, collapse = "，")
    )
  }

  # 使用 x/y 接口，避免中文、空格、斜杠和单位符号造成公式解析问题
  set.seed(spec$seed)
  model <- randomForest(
    x = df[predictor_cols],
    y = df[[spec$target]],
    ntree = 1000,
    importance = TRUE,
    na.action = na.fail
  )

  # type=1、scale=TRUE 对应置换重要性 %IncMSE
  incmse_matrix <- importance(model, type = 1, scale = TRUE)
  importance_table <- data.frame(
    Gas = spec$gas,
    Variable = rownames(incmse_matrix),
    IncMSE = as.numeric(incmse_matrix[, 1]),
    stringsAsFactors = FALSE
  )
  importance_table <- importance_table[order(importance_table$IncMSE, decreasing = TRUE), ]

  observed <- df[[spec$target]]
  oob_pred <- model$predicted
  oob_rmse <- sqrt(mean((observed - oob_pred)^2))
  oob_r2 <- 1 - sum((observed - oob_pred)^2) /
    sum((observed - mean(observed))^2)

  summary_table <- data.frame(
    Gas = spec$gas,
    Sheet = spec$sheet,
    Target = spec$target,
    SampleSize = nrow(df),
    PredictorCount = length(predictor_cols),
    Trees = model$ntree,
    OOB_RMSE = oob_rmse,
    OOB_R2 = oob_r2,
    stringsAsFactors = FALSE
  )

  list(
    spec = spec,
    model = model,
    importance = importance_table,
    summary = summary_table
  )
}

results <- lapply(analysis_specs, run_one_rf)


importance_table <- do.call(rbind, lapply(results, function(x) x$importance))
importance_table$Variable <- unname(short_names[importance_table$Variable])
stopifnot(!anyNA(importance_table$Variable))
write.csv(importance_table, file.path(output_dir, "rf_environment_importance.csv"), row.names = FALSE)
summary_table <- do.call(rbind, lapply(results, function(x) x$summary))
write.csv(summary_table, file.path(output_dir, "rf_oob_summary.csv"), row.names = FALSE)
