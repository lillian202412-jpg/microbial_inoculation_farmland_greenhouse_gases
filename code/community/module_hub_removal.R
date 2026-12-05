# ============================================================================
# 网络鲁棒性分析：模块Hub删除攻击
# ============================================================================

# 1. 环境设置 ================================================================
library(igraph)
library(tidyverse)
library(ggplot2)

# ==================== 统一主题（仅去网格） ====================
theme_set(
  theme_classic(base_size = 14) +
    theme(
      panel.grid = element_blank(),
      axis.line = element_line(color = "black"),
      axis.ticks = element_line(color = "black")
    )
)

# 2. 读取数据 ================================================================
ck_edge <- read.csv("CK_edge_list.csv")
mi_edge <- read.csv("MI_edge_list.csv")

# 3. 构建网络 ================================================================
g_ck <- graph_from_data_frame(ck_edge, directed = FALSE)
g_mi <- graph_from_data_frame(mi_edge, directed = FALSE)

cat("========== 网络基本信息 ==========\n")
cat("CK网络 - 节点数:", vcount(g_ck), " 边数:", ecount(g_ck), "\n")
cat("MI网络 - 节点数:", vcount(g_mi), " 边数:", ecount(g_mi), "\n\n")

# 4. Louvain社区检测 =========================================================
ck_comm <- cluster_louvain(g_ck)
mi_comm <- cluster_louvain(g_mi)

cat("CK网络社区数:", length(ck_comm), "\n")
cat("MI网络社区数:", length(mi_comm), "\n\n")

# 5. 计算Zi-Pi指标（完全未修改）===============================================
calc_Zi_Pi <- function(g, comm){
  membership <- membership(comm)
  nodes <- V(g)$name
  A <- as.matrix(as_adjacency_matrix(g))
  
  Zi <- rep(0, length(nodes))
  Pi <- rep(0, length(nodes))
  names(Zi) <- nodes
  names(Pi) <- nodes
  
  for(v in nodes){
    mod <- membership[v]
    same_mod <- names(membership[membership == mod])
    
    ki <- degree(g, v)
    ki_in <- sum(A[v, same_mod])
    
    if(length(same_mod) > 1){
      within_deg <- sapply(same_mod, function(u) sum(A[u, same_mod]))
      
      if(sd(within_deg) == 0){
        Zi[v] <- 0
      } else {
        Zi[v] <- (ki_in - mean(within_deg)) / sd(within_deg)
      }
    } else {
      Zi[v] <- 0
    }
    
    if(ki == 0){
      Pi[v] <- 0
    } else {
      ki_m <- tapply(A[v, ], membership, sum)
      Pi[v] <- 1 - sum((ki_m / ki)^2)
    }
  }
  
  return(data.frame(Name = nodes, Zi = Zi, Pi = Pi, stringsAsFactors = FALSE))
}

cat("计算Zi-Pi指标...\n")
node_ck <- calc_Zi_Pi(g_ck, ck_comm)
node_mi <- calc_Zi_Pi(g_mi, mi_comm)
cat("完成\n\n")

# 6. Hub识别（未动）===========================================================
identify_hubs <- function(df, g, comm, zi_threshold = 2.5){
  pi_threshold <- quantile(df$Pi[df$Pi > 0], 0.75, na.rm = TRUE)
  pi_threshold <- min(pi_threshold, 0.62)
  
  hubs <- df$Name[df$Zi > zi_threshold & df$Pi <= pi_threshold]
  hubs <- hubs[!is.na(hubs)]
  hubs <- intersect(hubs, V(g)$name)
  
  if(length(hubs) == 0){
    comm_members <- split(V(g)$name, membership(comm))
    hubs <- sapply(comm_members, function(mod_nodes){
      mod_nodes[which.max(degree(g, mod_nodes))]
    })
  }
  
  hubs
}

hub_ck <- identify_hubs(node_ck, g_ck, ck_comm)
hub_mi <- identify_hubs(node_mi, g_mi, mi_comm)

# 7. Hub删除模拟 ==============================================================
hub_once <- function(g, hub_list, rm_num = 3){
  rm_num <- min(rm_num, length(hub_list))
  if(rm_num == 0) return(1)
  
  rmv <- sample(hub_list, rm_num)
  g2 <- delete_vertices(g, rmv)
  
  if(vcount(g2) < 2) return(0)
  
  comps <- components(g2)
  return(max(comps$csize) / vcount(g))
}

hub_bootstrap <- function(g, hub_list, nperm = 200, fixed_k = 3){
  fixed_k <- min(fixed_k, length(hub_list))
  if(fixed_k == 0) return(rep(1, nperm))
  
  replicate(nperm, hub_once(g, hub_list, fixed_k))
}

set.seed(123)
ck_dist <- hub_bootstrap(g_ck, hub_ck)
mi_dist <- hub_bootstrap(g_mi, hub_mi)

# 8. t检验 ================================================================
t_res <- t.test(ck_dist, mi_dist)
pval <- t_res$p.value

sig <- ifelse(pval < 0.001, "***",
              ifelse(pval < 0.01, "**",
                     ifelse(pval < 0.05, "*", "ns")))

# ==================== 9. Hub鲁棒性图（去网格） ====================
df_hub <- data.frame(
  group = c(rep("CK", length(ck_dist)), rep("MI", length(mi_dist))),
  value = c(ck_dist, mi_dist)
)

p1 <- ggplot(df_hub, aes(x = group, y = value, fill = group)) +
  geom_boxplot(width = 0.5, alpha = 0.7, outlier.shape = NA) +
  geom_jitter(width = 0.1, alpha = 0.4, size = 1.2) +
  annotate("text",
           x = 1.5,
           y = max(df_hub$value) * 1.02,
           label = sig,
           size = 6,
           fontface = "bold") +
  scale_fill_manual(values = c("CK" = "#F4BC2A", "MI" = "#42B76C")) +
  theme(legend.position = "none") +
  labs(
    x = "",
    y = "Remaining taxa proportion (largest component)",
    title = "Robustness after module hub removal",
    subtitle = paste("t-test p-value:", format(pval, scientific = TRUE, digits = 3))
  )

print(p1)

# ==================== 10. Zi-Pi图（完全未改动结构，仅去theme_bw） ====================
plot_data <- rbind(
  cbind(node_ck, group = "CK"),
  cbind(node_mi, group = "MI")
)

plot_data$type <- "Other"
plot_data$type[plot_data$Zi > 2.5 & plot_data$Pi <= 0.62] <- "Module hubs"
plot_data$type[plot_data$Zi > 2.5 & plot_data$Pi > 0.62] <- "Connectors"
plot_data$type[plot_data$Zi <= 2.5 & plot_data$Pi > 0.62] <- "Peripheral"

p2 <- ggplot(plot_data, aes(x = Zi, y = Pi, color = group, shape = type)) +
  geom_point(alpha = 0.7, size = 3.5) +
  geom_vline(xintercept = 2.5, linetype = "dashed", color = "gray30") +
  geom_hline(yintercept = 0.62, linetype = "dashed", color = "gray30") +
  annotate("text", x = 1.2, y = 0.85, label = "Peripheral", size = 3, color = "gray40") +
  annotate("text", x = 4.0, y = 0.85, label = "Module hubs", size = 3, color = "gray40") +
  annotate("text", x = 4.0, y = 0.35, label = "Connectors", size = 3, color = "gray40") +
  annotate("text", x = 1.2, y = 0.35, label = "Non-hubs", size = 3, color = "gray40") +
  scale_color_manual(values = c("CK" = "#F4BC2A", "MI" = "#42B76C")) +
  scale_shape_manual(values = c("Module hubs" = 17, "Connectors" = 15, 
                                "Peripheral" = 1, "Other" = 16)) +
  theme(legend.position = "bottom") +
  labs(
    title = "Zi-Pi classification of nodes",
    subtitle = "Dashed lines: Zi = 2.5 | Pi = 0.62",
    x = expression("Within-module degree (Z"["i"]*")"),
    y = expression("Participation coefficient (P"["i"]*")")
  )

print(p2)
# ==================== 输出 Hub 删除攻击的所有点值并保存表格 ====================
cat("=== CK group (200 values) ===\n")
print(round(ck_dist, 6))   # 保留6位小数，便于查看

cat("\n=== MI group (200 values) ===\n")
print(round(mi_dist, 6))

# 保存为 CSV 表格（推荐，直接用 Excel 打开）
write.csv(df_hub, "hub_attack_values.csv", row.names = FALSE)
