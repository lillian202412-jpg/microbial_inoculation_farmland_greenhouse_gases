library(igraph)
library(tidyverse)
library(ggplot2)

# ==================== 统一主题（关键） ====================
theme_set(
  theme_classic(base_size = 14) +
    theme(
      panel.grid = element_blank(),
      axis.line = element_line(color = "black"),
      axis.ticks = element_line(color = "black")
    )
)

# 读取 edge list
ck_edge <- read.csv("CK_edge_list.csv")
mi_edge <- read.csv("MI_edge_list.csv")

# 构建网络
g_ck <- graph_from_data_frame(ck_edge, directed = FALSE)
g_mi <- graph_from_data_frame(mi_edge, directed = FALSE)

# 单次随机删除
random_once <- function(g, rm.percent = 0.5){
  n <- vcount(g)
  rmv <- sample(1:n, round(n * rm.percent))
  g2 <- delete_vertices(g, rmv)
  
  if(vcount(g2) == 0) return(0)
  
  comps <- components(g2)
  max(comps$csize) / n
}


# 多次重复
random_dist <- function(g, nperm = 100, rm.percent = 0.5){
  replicate(nperm, random_once(g, rm.percent))
}

# 执行
set.seed(123)
ck_dist <- random_dist(g_ck, nperm = 100)
mi_dist <- random_dist(g_mi, nperm = 100)

# t检验
t_result <- t.test(ck_dist, mi_dist)
pval <- t_result$p.value

# 显著性标记
sig <- ifelse(pval < 0.001, "***",
              ifelse(pval < 0.01, "**",
                     ifelse(pval < 0.05, "*", "ns")))

# 数据
df <- data.frame(
  group = c(rep("CK", length(ck_dist)),
            rep("MI", length(mi_dist))),
  value = c(ck_dist, mi_dist)
)

# ==================== 绘图 ====================
p <- ggplot(df, aes(x = group, y = value, fill = group)) +
  geom_boxplot(alpha = 0.7, outlier.shape = NA) +
  geom_jitter(width = 0.1, alpha = 0.4, size = 1.5) +
  annotate("text",
           x = 1.5,
           y = max(df$value) * 1.05,
           label = sig,
           size = 6,
           fontface = "bold") +
  scale_fill_manual(values = c("CK" = "#E47B26", "MI" = "#206E9E")) +
  theme(legend.position = "none") +
  labs(
    x = "",
    y = "Remaining species proportion",
    title = "Random attack robustness",
    subtitle = paste("t-test p-value:", format(pval, scientific = TRUE, digits = 3))
  )

print(p)
# ==================== 输出所有点的值并保存表格 ====================
cat("=== CK group (100 values) ===\n")
print(round(ck_dist, 6))   # 保留6位小数，便于查看

cat("\n=== MI group (100 values) ===\n")
print(round(mi_dist, 6))

# 保存为Excel可直接打开的CSV表格
write.csv(df, "random_attack_values.csv", row.names = FALSE)

ggsave("random_removal.pdf", p, width = 9, height = 6)
