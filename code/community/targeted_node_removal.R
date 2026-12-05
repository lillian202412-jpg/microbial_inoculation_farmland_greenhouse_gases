library(igraph)
library(tidyverse)
library(ggplot2)

# =====================
# 1. 读网络
# =====================
ck_edge <- read.csv("CK_edge_list.csv")
mi_edge <- read.csv("MI_edge_list.csv")

g_ck <- graph_from_data_frame(ck_edge, directed = FALSE)
g_mi <- graph_from_data_frame(mi_edge, directed = FALSE)

# =====================
# 2. Natural Connectivity 函数
# =====================
natcon <- function(g){
  A <- as.matrix(as_adjacency_matrix(g))
  eig <- eigen(A, only.values = TRUE)$values
  eig <- Re(eig)
  log(mean(exp(eig)))
}

# =====================
# 3. NC（betweenness攻击）
# =====================
nc_betweenness <- function(g){
  ord <- order(betweenness(g), decreasing = TRUE)
  n <- vcount(g)
  
  sapply(1:round(n * 0.8), function(i){
    g2 <- delete_vertices(g, ord[1:i])
    if(vcount(g2) < 2) return(NA)
    natcon(g2)
  })
}

# ⭐ 必须运行
nc_ck <- nc_betweenness(g_ck)
nc_mi <- nc_betweenness(g_mi)

# =====================
# 4. 对齐长度（SCI标准）
# =====================
df_nc <- rbind(
  data.frame(step = seq_along(nc_ck) / vcount(g_ck), value = nc_ck, group = "CK"),
  data.frame(step = seq_along(nc_mi) / vcount(g_mi), value = nc_mi, group = "MI")
)
write.csv(df_nc, "natural_connectivity.csv", row.names = FALSE)

# =====================
# 5. 画图（已修改颜色 + 尺寸 + 字体）
# =====================
p <- ggplot(df_nc, aes(step, value, color = group)) +
  geom_line(linewidth = 1.2) +
  scale_color_manual(values = c("CK" = "#F4BC2A", "MI" = "#42B76C")) +   # CK黄色 + mi绿色
  theme_bw() +
  theme(
    panel.grid = element_blank(),
    panel.border = element_rect(color = "black", linewidth = 0.8),
    plot.title = element_text(hjust = 0.5, face = "bold", size = 14, family = "sans"),
    axis.title = element_text(size = 12, family = "sans"),
    axis.text = element_text(size = 10, family = "sans"),
    legend.position = "top",
    legend.title = element_text(size = 11, family = "sans"),
    legend.text = element_text(size = 10, family = "sans")
  ) +
  labs(
    x = "Proportion of nodes removed (betweenness-based)",
    y = "Natural Connectivity",
    title = "Network robustness (NC)",
    color = "Group"
  )


print(p)

ggsave("natural_connectivity.pdf", p, width = 9, height = 6)
