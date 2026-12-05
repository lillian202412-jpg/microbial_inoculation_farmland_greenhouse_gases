# --- 1. 环境准备 ---

library(tidyverse)
library(microeco)
library(magrittr)
library(ggplot2)

# --- 2. 数据读取与对象构建 ---
otu <- read.csv("otu_co.csv", row.names = 1)
sample <- read.csv("sample_co.csv", row.names = 1)
tax <- read.csv("sequence_genus_co.csv", row.names = 1)

data_nf <- microtable$new(
  otu_table = otu,
  sample_table = sample,
  tax_table = tax
)

# 关键：整理分类信息（确保进化树能识别层级）
data_nf$tax_table <- tidy_taxonomy(data_nf$tax_table)

# 抽平
data <- clone(data_nf)
data$rarefy_samples(sample.size = min(data_nf$sample_sums()))

# 锁定分组顺序
data$sample_table$Group <- factor(data$sample_table$Group, 
                                  levels = c("CK", "MI"))

# --- 3. LEfSe 计算 ---
l1 <- trans_diff$new(
  dataset = data,
  method = "lefse",
  group = "Group",
  taxa_level = "all",
  alpha = 0.05,
  p_adjust_method = "none",
  lefse_norm = 1000000,
  lda_log10 = 2 # 设定LDA阈值
)


# ==========================================
# 5. 进化分支图美化 (Cladogram) - 去掉图例和标签
# ==========================================
# ==========================================
# 完全不显示文字标签的纯净圈图
# ==========================================
mycol <- c("CK" = "#F4BC2A", "MI" = "#42B76C")

p_clad <- l1$plot_diff_cladogram(
  use_taxa_num = 400,
  use_feature_num = 20,
  clade_label_level = 5,
  group_order = c("CK", "MI"),
  color = mycol,
  node_size_offset = 0.8,
  annotation_shape = 22,
  annotation_shape_size = 4,
  alpha = 0.25
)

# 移除所有文本标签
p_clad <- p_clad +
  scale_fill_manual(values = mycol, aesthetics = "fill", guide = "none") +
  scale_color_manual(values = mycol, aesthetics = "colour", guide = "none") +
  theme(
    plot.margin = margin(0, 0, 0, 0),
    legend.position = "none"
  )

# 移除文本图层
text_layers <- which(sapply(p_clad$layers, function(x) any(grepl("Text", class(x$geom)))))
if(length(text_layers) > 0) {
  p_clad$layers <- p_clad$layers[-text_layers]
}

print(p_clad)

write.csv(l1$res_diff, "lefse_results.csv", row.names = FALSE)

ggsave("lefse_cladogram.pdf", p_clad, width = 9, height = 6)
