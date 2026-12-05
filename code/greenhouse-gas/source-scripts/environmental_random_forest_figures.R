# ============================================================
# 三种气体随机森林分析
# (A) CH4：RF_CH；(B) CO2：RF_CO；(C) N2O：RF_NO
# 每个工作表：第1列为因变量，后面8列为环境因子
# ============================================================

# 首次运行如提示缺包，请先取消下一行开头的 # 并运行一次：
# install.packages(c("randomForest", "readxl", "ggplot2", "dplyr", "writexl", "patchwork"))

required_packages <- c(
  "randomForest", "readxl", "ggplot2", "dplyr", "writexl", "patchwork"
)

missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]

if (length(missing_packages) > 0) {
  stop(
    "缺少 R 包：", paste(missing_packages, collapse = ", "),
    "\n请先重新启动 R，然后运行：install.packages(c(",
    paste(sprintf('"%s"', missing_packages), collapse = ", "),
    "))"
  )
}

suppressPackageStartupMessages({
  library(randomForest)
  library(readxl)
  library(ggplot2)
  library(dplyr)
  library(writexl)
  library(patchwork)
})

# ---------- 1. 文件与分析设置 ----------
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) {
  stop("Usage: Rscript environmental_random_forest_figures.R INPUT_WORKBOOK OUTPUT_DIRECTORY")
}
file_path <- args[[1]]
output_dir <- args[[2]]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

if (!file.exists(file_path)) {
  stop("找不到数据文件：", file_path)
}

# 顺序与示例图一致：CH4、CO2、N2O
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
  ) %>%
    arrange(desc(IncMSE))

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

# ---------- 3. 单个面板绘图函数 ----------
make_panel <- function(result) {
  spec <- result$spec

  plot_data <- result$importance %>%
    mutate(
      DisplayName = unname(short_names[Variable]),
      DisplayName = ifelse(is.na(DisplayName), Variable, DisplayName)
    ) %>%
    arrange(IncMSE) %>%
    mutate(
      DisplayName = factor(DisplayName, levels = DisplayName),
      Facet = spec$facet
    )

  ggplot(plot_data, aes(x = DisplayName, y = IncMSE)) +
    geom_hline(yintercept = 0, colour = "#555555", linewidth = 0.45) +
    geom_col(width = 0.58, fill = spec$color) +
    coord_flip() +
    facet_wrap(~ Facet, ncol = 1, labeller = label_parsed) +
    scale_y_continuous(expand = expansion(mult = c(0.03, 0.08))) +
    labs(x = NULL, y = "%IncMSE") +
    theme_classic(base_family = "Microsoft YaHei", base_size = 12) +
    theme(
      aspect.ratio = 1.0,
      legend.position = "none",
      strip.background = element_rect(
        fill = "#C7BA82", colour = "#666666", linewidth = 0.8
      ),
      strip.text = element_text(
        family = "Arial", size = 14, colour = "black"
      ),
      panel.border = element_rect(
        colour = "#555555", fill = NA, linewidth = 0.8
      ),
      axis.line = element_blank(),
      axis.text = element_text(colour = "black"),
      axis.text.y = element_text(size = 9.5, face = "bold"),
      axis.title.x = element_text(size = 11.5,face = "bold",  margin = margin(t = 7)),
      axis.ticks = element_line(colour = "#555555", linewidth = 0.55),
      panel.grid = element_blank(),
      plot.margin = margin(12, 8, 7, 12)
    )
}

panels <- lapply(results, make_panel)

combined_plot <- wrap_plots(panels, ncol = 3) +
  plot_annotation(
    tag_levels = "A",
    tag_prefix = "(",
    tag_suffix = ")"
  ) &
  theme(
    plot.tag = element_text(
      family = "Arial", face = "bold", size = 15, colour = "black"
    ),
    plot.tag.position = c(0.005, 1.025)
  )

# ---------- 4. 保存三联图、结果表和模型 ----------
plot_path <- file.path(output_dir, "三种气体_随机森林变量重要性.png")
excel_path <- file.path(output_dir, "三种气体_随机森林分析结果.xlsx")
model_path <- file.path(output_dir, "三种气体_randomForest_models.rds")

# 提前检查输出Excel是否被WPS/Excel占用
check_output_lock <- function(path) {
  if (!file.exists(path)) return(invisible(TRUE))

  test_connection <- try(file(path, open = "r+b"), silent = TRUE)
  if (inherits(test_connection, "try-error")) {
    stop(
      "无法覆盖输出文件：", path,
      "\n请先在 WPS/Excel 中关闭这个结果文件，然后重新运行脚本。"
    )
  }
  close(test_connection)
  invisible(TRUE)
}

check_output_lock(excel_path)

ggsave(
  filename = plot_path,
  plot = combined_plot,
  width = 15.5,
  height = 5.3,
  units = "in",
  dpi = 600,
  bg = "white"
)

importance_ch <- results[[1]]$importance
importance_co <- results[[2]]$importance
importance_no <- results[[3]]$importance
model_summary <- bind_rows(lapply(results, function(x) x$summary))

write_xlsx(
  list(
    "CH4变量重要性" = importance_ch,
    "CO2变量重要性" = importance_co,
    "N2O变量重要性" = importance_no,
    "模型摘要" = model_summary
  ),
  path = excel_path
)

models <- setNames(
  lapply(results, function(x) x$model),
  vapply(results, function(x) x$spec$gas, character(1))
)
saveRDS(models, model_path)

# ---------- 5. 控制台输出 ----------
cat("\n三种气体随机森林分析完成。\n\n")
print(model_summary)

for (result in results) {
  cat("\n", result$spec$gas, "变量重要性：\n", sep = "")
  print(result$importance)
}

cat("\n结果文件：\n")
cat("三联图：", plot_path, "\n")
cat("结果表：", excel_path, "\n")
cat("模型：", model_path, "\n")
