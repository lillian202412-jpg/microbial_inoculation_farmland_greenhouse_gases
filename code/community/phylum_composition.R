library(tidyverse)
library(RColorBrewer)

# =========================
# 1. 读取数据
# =========================
ck_data <- read.csv("1ck_genus_relative_abundance.csv",
                    row.names = 1, check.names = FALSE)
mi_data <- read.csv("1mi_genus_relative_abundance.csv",
                    row.names = 1, check.names = FALSE)

# =========================
# 2. 分离丰度与分类信息（最后7列为分类）
# =========================
n_tax <- 7
ck_abun <- ck_data[, 1:(ncol(ck_data) - n_tax)]
ck_tax <- ck_data[, (ncol(ck_data) - n_tax + 1):ncol(ck_data)]
mi_abun <- mi_data[, 1:(ncol(mi_data) - n_tax)]
mi_tax <- mi_data[, (ncol(mi_data) - n_tax + 1):ncol(mi_data)]

ck_abun$ASV <- rownames(ck_abun)
mi_abun$ASV <- rownames(mi_abun)
ck_tax$ASV <- rownames(ck_tax)
mi_tax$ASV <- rownames(mi_tax)

# =========================
# 3. 长格式转换 + 合并 phylum
# =========================
ck_long <- ck_abun %>%
  pivot_longer(cols = -ASV, names_to = "Sample", values_to = "Abundance") %>%
  mutate(Group = "CK")

mi_long <- mi_abun %>%
  pivot_longer(cols = -ASV, names_to = "Sample", values_to = "Abundance") %>%
  mutate(Group = "MI")

dat <- bind_rows(ck_long, mi_long)

# 合并 phylum
dat <- dat %>%
  left_join(ck_tax %>% select(ASV, phylum = phylum), by = "ASV") %>%
  left_join(mi_tax %>% select(ASV, phylum_mi = phylum), by = "ASV") %>%
  mutate(phylum = coalesce(phylum, phylum_mi)) %>%
  select(-phylum_mi)

dat$phylum[is.na(dat$phylum) | dat$phylum == ""] <- "Unclassified"

# =========================
# 4. 计算每个样本每个门的相对丰度
# =========================
sample_phylum <- dat %>%
  group_by(Sample, Group, phylum) %>%
  summarise(Abundance = sum(Abundance, na.rm = TRUE), .groups = "drop")

sample_total <- sample_phylum %>%
  group_by(Sample) %>%
  summarise(Total = sum(Abundance, na.rm = TRUE), .groups = "drop")

sample_phylum <- sample_phylum %>%
  left_join(sample_total, by = "Sample") %>%
  mutate(Relative_abundance = Abundance / Total * 100)

# =========================
# 5. 选取前15个门 + Other
# =========================
top15_phyla <- sample_phylum %>%
  group_by(phylum) %>%
  summarise(Total_abun = sum(Relative_abundance)) %>%
  arrange(desc(Total_abun)) %>%
  slice(1:15) %>%
  pull(phylum)

plot_data <- sample_phylum %>%
  mutate(phylum = ifelse(phylum %in% top15_phyla, phylum, "Other")) %>%
  group_by(Sample, Group, phylum) %>%
  summarise(Relative_abundance = sum(Relative_abundance), .groups = "drop")

# =========================
# 6. 【优化配色】—— 期刊风格专业配色方案
# =========================
# 使用更优雅、区分度高、适合发表的颜色组合（推荐方案）
set.seed(123)

# 方案一（推荐）：基于 "Paired" + "Set2" 调和，色彩柔和且专业
phylum_colors <- c(
  colorRampPalette(brewer.pal(12, "Paired"))(12),     # 前12个用Paired（区分明显）
  colorRampPalette(brewer.pal(8, "Set2"))(3),         # 后3个用Set2补充
  "#BEBEBE"                                           # Other 用中性灰
)

# 如果你想要更高级的期刊风，可以换成下面这个方案（更柔和现代）：
# phylum_colors <- c(
#   brewer.pal(8, "Set2"), 
#   brewer.pal(8, "Dark2")[1:7],
#   "#A6A6A6"  # Other
# )

names(phylum_colors) <- c(top15_phyla, "Other")

# =========================
# 7. 绘制堆积柱状图
# =========================
p <- ggplot(plot_data, aes(x = Sample, y = Relative_abundance, fill = phylum)) +
  geom_bar(stat = "identity", position = "stack", width = 0.85,
           color = "white", linewidth = 0.2) +
  
  scale_fill_manual(values = phylum_colors, name = "Phylum") +
  
  facet_wrap(~ Group, scales = "free_x", nrow = 1) +
  
  labs(
    title = "Phylum-level Relative Abundance across Samples",
    x = "Sample",
    y = "Relative Abundance (%)"
  ) +
  
  theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(size = 16, face = "bold", hjust = 0.5),
    axis.title.x = element_text(size = 13, face = "bold"),
    axis.title.y = element_text(size = 13, face = "bold"),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 8.5),
    strip.text = element_text(size = 14, face = "bold"),
    legend.position = "right",
    legend.title = element_text(size = 12, face = "bold"),
    legend.text = element_text(size = 10),
    panel.grid.major.x = element_blank(),
    panel.spacing = unit(1.2, "lines")
  )

print(p)

ggsave("phylum_composition.pdf", p, width = 9, height = 6)
