# ============================================================
# 三种温室气体 × 8个环境因子的线性混合效应模型（共24个模型/图）
# 固定效应：单个环境因子
# 随机效应：study（由 Sheet2 的 number 列恢复）
# 模型：Hedges' g ~ predictor + (1 | study)
# ============================================================

# 首次运行如提示缺包，请先重启 R，然后取消下一行开头的 # 并运行一次：
# install.packages(c("readxl", "lme4", "lmerTest", "ggplot2", "dplyr", "patchwork"))

required_packages <- c("readxl", "lme4", "lmerTest", "ggplot2", "dplyr", "patchwork")
missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]

if (length(missing_packages) > 0) {
  stop(
    "缺少 R 包：", paste(missing_packages, collapse = ", "),
    "\n请先重启 R，然后运行：install.packages(c(",
    paste(sprintf('"%s"', missing_packages), collapse = ", "),
    "))"
  )
}

suppressPackageStartupMessages({
  library(readxl)
  library(lme4)
  library(lmerTest)
  library(ggplot2)
  library(dplyr)
  library(patchwork)
})

# ---------- 1. 文件与分析设置 ----------
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) {
  stop("Usage: Rscript environmental_lmer_figures.R INPUT_WORKBOOK OUTPUT_DIRECTORY")
}
file_path <- args[[1]]
output_dir <- args[[2]]
png_dir <- file.path(output_dir, "PNG_24张")
pdf_dir <- file.path(output_dir, "PDF_24张")

dir.create(png_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(pdf_dir, recursive = TRUE, showWarnings = FALSE)

if (!file.exists(file_path)) {
  stop("找不到数据文件：", file_path)
}

# 默认不进行IQR离群值删除。只有研究方案事先规定时才改为 TRUE。
remove_response_outliers <- FALSE

# 三个分析数据表及配色
gas_specs <- list(
  list(sheet = "RF_CH", target = "CH", gas = "CH4", display = "CH₄", color = "#A81778"),
  list(sheet = "RF_CO", target = "CO", gas = "CO2", display = "CO₂", color = "#86AEA9"),
  list(sheet = "RF_NO", target = "NO", gas = "N2O", display = "N₂O", color = "#EF3B33")
)

# 八个环境因子：完整列名、图中缩写和文件名代码
variable_specs <- data.frame(
  column = c(
    "海拔_GloElev_30as (m)",
    "平均气温_TerraClimate (°C)",
    "累计降水量 (mm)",
    "平均VPD (kPa)",
    "平均土壤储水量 (mm)",
    "平均太阳辐射 (W/m²)",
    "累计PET (mm)",
    "试验期P/PET比"
  ),
  short = c("Elev", "Tavg", "Prec", "VPD", "SWS", "SR", "PET", "P/PET"),
  axis = c(
    "Elev (m)",
    "Tavg (°C)",
    "Prec (mm)",
    "VPD (kPa)",
    "SWS (mm)",
    "SR (W m⁻²)",
    "PET (mm)",
    "P/PET"
  ),
  file_code = c("Elev", "Tavg", "Prec", "VPD", "SWS", "SR", "PET", "P_PET"),
  stringsAsFactors = FALSE
)

# ---------- 2. 从 Sheet2 恢复 study，并与 RF 表逐行核对 ----------
source_data <- read_excel(file_path, sheet = "Sheet2")
source_names <- names(source_data)

study_col <- "number"
effect_col <- "G"
gas_indicator_candidates <- grep(
  "^Detailed measurement indicators:", source_names, value = TRUE
)

if (!study_col %in% source_names || !effect_col %in% source_names) {
  stop("Sheet2 中未找到 number 或 G 列，无法恢复 study 分组。")
}

if (length(gas_indicator_candidates) != 1) {
  stop("Sheet2 中无法唯一识别温室气体指标列。")
}

gas_indicator_col <- gas_indicator_candidates[1]
env_cols <- variable_specs$column

missing_env_source <- setdiff(env_cols, source_names)
if (length(missing_env_source) > 0) {
  stop("Sheet2 缺少环境因子列：", paste(missing_env_source, collapse = "，"))
}

prepare_gas_data <- function(spec) {
  rf_data <- read_excel(file_path, sheet = spec$sheet)
  names(rf_data) <- trimws(names(rf_data))

  expected_cols <- c(spec$target, env_cols)
  missing_rf_cols <- setdiff(expected_cols, names(rf_data))
  if (length(missing_rf_cols) > 0) {
    stop(spec$sheet, " 缺少列：", paste(missing_rf_cols, collapse = "，"))
  }

  # RF表只保留因变量和8个环境因子，并转成数值
  rf_selected <- as.data.frame(rf_data[expected_cols])
  for (nm in expected_cols) {
    rf_selected[[nm]] <- suppressWarnings(as.numeric(rf_selected[[nm]]))
  }

  if (any(!complete.cases(rf_selected))) {
    stop(spec$sheet, " 中存在缺失值或非数值，不能直接拟合。")
  }

  # Sheet2中选择对应气体、效应值、study和完整环境数据
  gas_rows <- as.character(source_data[[gas_indicator_col]]) == spec$target
  source_selected <- as.data.frame(
    source_data[gas_rows, c(study_col, effect_col, env_cols)]
  )
  names(source_selected)[1:2] <- c("study", "response")
  source_selected <- source_selected[complete.cases(source_selected), , drop = FALSE]

  for (nm in c("response", env_cols)) {
    source_selected[[nm]] <- suppressWarnings(as.numeric(source_selected[[nm]]))
  }

  # 必须逐行精确对应，避免把错误的study编号附加到RF数据
  rf_compare <- unname(as.matrix(rf_selected[c(spec$target, env_cols)]))
  source_compare <- unname(as.matrix(source_selected[c("response", env_cols)]))

  rows_match <- nrow(rf_compare) == nrow(source_compare) &&
    isTRUE(all.equal(
      rf_compare,
      source_compare,
      tolerance = 1e-10,
      check.attributes = FALSE
    ))

  if (!rows_match) {
    stop(
      spec$sheet,
      " 与 Sheet2 中对应气体的记录不能逐行匹配，无法可靠恢复study。",
      "\n请不要调整RF表的行顺序，或在RF表中直接增加study列。"
    )
  }

  analysis_data <- rf_selected
  names(analysis_data)[1] <- "response"
  analysis_data$study <- factor(source_selected$study)

  # 可选：按每种气体的响应变量执行1.5×IQR筛选
  if (remove_response_outliers) {
    q1 <- quantile(analysis_data$response, 0.25, type = 2)
    q3 <- quantile(analysis_data$response, 0.75, type = 2)
    iqr_value <- q3 - q1
    lower <- q1 - 1.5 * iqr_value
    upper <- q3 + 1.5 * iqr_value
    analysis_data <- analysis_data[
      analysis_data$response >= lower & analysis_data$response <= upper,
      , drop = FALSE
    ]
    analysis_data$study <- droplevels(analysis_data$study)
  }

  if (nlevels(analysis_data$study) < 5) {
    stop(spec$sheet, " 的study组数少于5，混合效应模型不稳定。")
  }

  list(data = analysis_data, spec = spec)
}

prepared_data <- lapply(gas_specs, prepare_gas_data)
names(prepared_data) <- vapply(gas_specs, function(x) x$gas, character(1))

# ---------- 3. 拟合一个环境因子的混合效应模型 ----------
fit_one_model <- function(prepared, variable_row) {
  spec <- prepared$spec
  var_name <- variable_row$column

  model_data <- data.frame(
    response = prepared$data$response,
    predictor = prepared$data[[var_name]],
    study = prepared$data$study
  )

  if (length(unique(model_data$predictor)) < 3) {
    return(list(
      success = FALSE,
      stats = data.frame(
        Gas = spec$gas, Sheet = spec$sheet, Variable = var_name,
        ShortName = variable_row$short, N = nrow(model_data),
        StudyCount = nlevels(model_data$study), UniqueX = length(unique(model_data$predictor)),
        Estimate = NA, SE = NA, DF = NA, T_value = NA,
        P_value = NA, CI95_low = NA, CI95_high = NA,
        Standardized_slope = NA, Singular = NA,
        Model_message = "预测变量少于3个不同取值", stringsAsFactors = FALSE
      )
    ))
  }

  fit <- tryCatch(
    lmerTest::lmer(
      response ~ predictor + (1 | study),
      data = model_data,
      REML = TRUE,
      control = lme4::lmerControl(
        optimizer = "bobyqa",
        optCtrl = list(maxfun = 100000)
      )
    ),
    error = function(e) e
  )

  if (inherits(fit, "error")) {
    return(list(
      success = FALSE,
      stats = data.frame(
        Gas = spec$gas, Sheet = spec$sheet, Variable = var_name,
        ShortName = variable_row$short, N = nrow(model_data),
        StudyCount = nlevels(model_data$study), UniqueX = length(unique(model_data$predictor)),
        Estimate = NA, SE = NA, DF = NA, T_value = NA,
        P_value = NA, CI95_low = NA, CI95_high = NA,
        Standardized_slope = NA, Singular = NA,
        Model_message = conditionMessage(fit), stringsAsFactors = FALSE
      )
    ))
  }

  coef_table <- coef(summary(fit))
  estimate <- coef_table["predictor", "Estimate"]
  se_value <- coef_table["predictor", "Std. Error"]
  df_value <- coef_table["predictor", "df"]
  t_value <- coef_table["predictor", "t value"]
  p_value <- coef_table["predictor", "Pr(>|t|)"]

  critical_value <- if (is.finite(df_value) && df_value > 0) {
    qt(0.975, df = df_value)
  } else {
    qnorm(0.975)
  }

  ci_low <- estimate - critical_value * se_value
  ci_high <- estimate + critical_value * se_value
  standardized_slope <- estimate * sd(model_data$predictor) / sd(model_data$response)
  singular <- lme4::isSingular(fit, tol = 1e-4)

  convergence_message <- fit@optinfo$conv$lme4$messages
  if (is.null(convergence_message)) {
    convergence_message <- ""
  } else {
    convergence_message <- paste(convergence_message, collapse = "; ")
  }

  # 固定效应预测及其95%置信带
  prediction_data <- data.frame(
    predictor = seq(
      min(model_data$predictor),
      max(model_data$predictor),
      length.out = 200
    )
  )

  design_matrix <- model.matrix(~ predictor, data = prediction_data)
  beta <- lme4::fixef(fit)
  covariance <- as.matrix(vcov(fit))
  prediction_data$fit <- as.numeric(design_matrix %*% beta)
  prediction_data$se <- sqrt(diag(design_matrix %*% covariance %*% t(design_matrix)))
  prediction_data$lower <- prediction_data$fit - 1.96 * prediction_data$se
  prediction_data$upper <- prediction_data$fit + 1.96 * prediction_data$se

  stats <- data.frame(
    Gas = spec$gas,
    Sheet = spec$sheet,
    Variable = var_name,
    ShortName = variable_row$short,
    N = nrow(model_data),
    StudyCount = nlevels(model_data$study),
    UniqueX = length(unique(model_data$predictor)),
    Estimate = estimate,
    SE = se_value,
    DF = df_value,
    T_value = t_value,
    P_value = p_value,
    CI95_low = ci_low,
    CI95_high = ci_high,
    Standardized_slope = standardized_slope,
    Singular = singular,
    Model_message = convergence_message,
    stringsAsFactors = FALSE
  )

  list(
    success = TRUE,
    model = fit,
    model_data = model_data,
    prediction_data = prediction_data,
    stats = stats,
    spec = spec,
    variable = variable_row
  )
}

model_results <- list()
result_index <- 1

for (prepared in prepared_data) {
  for (i in seq_len(nrow(variable_specs))) {
    model_results[[result_index]] <- fit_one_model(prepared, variable_specs[i, ])
    result_index <- result_index + 1
  }
}

stats_table <- bind_rows(lapply(model_results, function(x) x$stats))
stats_table$P_BH_all24 <- p.adjust(stats_table$P_value, method = "BH")
stats_table <- stats_table %>%
  group_by(Gas) %>%
  mutate(P_BH_within_gas = p.adjust(P_value, method = "BH")) %>%
  ungroup()

# ---------- 4. 绘制单张关系图 ----------
format_p <- function(p) {
  if (is.na(p)) return("P = NA")
  if (p < 0.001) return("P < 0.001")
  paste0("P = ", formatC(p, format = "f", digits = 3))
}

make_plot <- function(result) {
  spec <- result$spec
  var_info <- result$variable
  p_value <- result$stats$P_value[1]

  annotation_text <- paste(
    spec$display,
    paste0("n = ", result$stats$N[1]),
    format_p(p_value),
    sep = "\n"
  )

  ggplot(result$model_data, aes(x = predictor, y = response)) +
    geom_hline(
      yintercept = 0,
      colour = "#B8B8B8",
      linewidth = 0.55,
      linetype = "dashed"
    ) +
    geom_ribbon(
      data = result$prediction_data,
      aes(x = predictor, ymin = lower, ymax = upper),
      inherit.aes = FALSE,
      fill = "#77A9D1",
      alpha = 0.25
    ) +
    geom_line(
      data = result$prediction_data,
      aes(x = predictor, y = fit),
      inherit.aes = FALSE,
      colour = "#315CF5",
      linewidth = 0.9
    ) +
    geom_point(
      colour = spec$color,
      alpha = 0.72,
      size = 2.4
    ) +
    annotate(
      "text",
      x = Inf,
      y = Inf,
      label = annotation_text,
      hjust = 1.08,
      vjust = 1.08,
      family = "Arial",
      size = 4.2,
      lineheight = 1.12
    ) +
    labs(
      x = var_info$axis,
      y = "Hedges' g"
    ) +
    theme_bw(base_family = "Arial", base_size = 12) +
    theme(
      aspect.ratio = 0.84,
      panel.grid = element_blank(),
      panel.border = element_rect(
        colour = "#8A8A8A", fill = NA, linewidth = 0.7
      ),
      axis.title = element_text(size = 12, colour = "black"),
      axis.text = element_text(size = 10, colour = "black"),
      axis.ticks = element_line(colour = "#777777", linewidth = 0.55),
      legend.position = "none",
      plot.margin = margin(8, 10, 6, 8)
    )
}

# ---------- 5. 输出24张PNG、24张PDF及3张八面板总览图 ----------
plot_lists <- setNames(vector("list", length(gas_specs)), vapply(gas_specs, function(x) x$gas, character(1)))
model_objects <- list()

for (i in seq_along(model_results)) {
  result <- model_results[[i]]
  if (!isTRUE(result$success)) next

  p <- make_plot(result)
  gas <- result$spec$gas
  var_code <- result$variable$file_code
  var_order <- match(result$variable$column, variable_specs$column)
  file_stub <- sprintf("%s_%02d_%s", gas, var_order, var_code)

  ggsave(
    file.path(png_dir, paste0(file_stub, ".png")),
    p,
    width = 4.4,
    height = 3.7,
    units = "in",
    dpi = 600,
    bg = "white"
  )

  ggsave(
    file.path(pdf_dir, paste0(file_stub, ".pdf")),
    p,
    width = 4.4,
    height = 3.7,
    units = "in",
    device = cairo_pdf
  )

  plot_lists[[gas]][[var_order]] <- p
  model_objects[[paste(gas, var_code, sep = "_")]] <- result$model
}

for (spec in gas_specs) {
  gas <- spec$gas
  valid_plots <- Filter(Negate(is.null), plot_lists[[gas]])
  if (length(valid_plots) == 0) next

  overview <- wrap_plots(valid_plots, ncol = 4) +
    plot_annotation(
      title = paste0(spec$display, "：8个环境因子的混合效应模型"),
      tag_levels = "A",
      tag_prefix = "(",
      tag_suffix = ")",
      theme = theme(
        plot.title = element_text(
          family = "Arial", face = "bold", size = 15, hjust = 0.5
        ),
        plot.tag = element_text(
          family = "Arial", face = "bold", size = 12
        )
      )
    )

  ggsave(
    file.path(output_dir, paste0(gas, "_8因子总览.png")),
    overview,
    width = 16,
    height = 7.4,
    units = "in",
    dpi = 600,
    bg = "white"
  )

  ggsave(
    file.path(output_dir, paste0(gas, "_8因子总览.pdf")),
    overview,
    width = 16,
    height = 7.4,
    units = "in",
    device = cairo_pdf
  )
}

# ---------- 6. 保存统计结果和模型 ----------
stats_path <- file.path(output_dir, "LME4_24模型统计结果.csv")
models_path <- file.path(output_dir, "LME4_24模型.rds")

write.csv(
  stats_table,
  stats_path,
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
saveRDS(model_objects, models_path)

cat("\n分析完成。\n")
cat("成功模型数：", sum(vapply(model_results, function(x) isTRUE(x$success), logical(1))), "/ 24\n", sep = "")
cat("PNG单图目录：", png_dir, "\n")
cat("PDF单图目录：", pdf_dir, "\n")
cat("统计结果：", stats_path, "\n")
cat("\n统计结果摘要：\n")
print(stats_table, n = 24, width = Inf)
