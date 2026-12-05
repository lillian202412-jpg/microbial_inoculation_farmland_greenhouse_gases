# ================================
# 0. 工作路径
# ================================

library(igraph)


# ================================
# 1. 读取数据
# ================================
ck <- read.csv("asv_ck_genus_t.csv", row.names = 1, check.names = FALSE)
mi <- read.csv("asv_mi_genus_t.csv", row.names = 1, check.names = FALSE)

ck[is.na(ck)] <- 0
mi[is.na(mi)] <- 0

# ================================
# 2. Top200筛选
# ================================
filter_top200 <- function(otu){
  
  otu <- as.data.frame(otu)
  otu <- otu[, sapply(otu, is.numeric)]
  
  mean_abund <- rowMeans(otu)
  
  top200 <- names(sort(mean_abund, decreasing = TRUE))[1:min(200, nrow(otu))]
  
  otu_filtered <- otu[top200, , drop = FALSE]
  
  return(otu_filtered)
}

ck_f <- filter_top200(ck)
mi_f <- filter_top200(mi)

cat("CK 维度:", dim(ck_f), "\n")
cat("MI 维度:", dim(mi_f), "\n")

# ================================
# 3. correlation
# ================================
get_cor <- function(otu){
  cor(t(otu), method = "spearman")
}

cor_ck <- get_cor(ck_f)
cor_mi <- get_cor(mi_f)

# ================================
# 4. edge list（✔ 修复版本）
# ================================
build_edge <- function(cor_mat, name){
  
  edges <- data.frame()
  
  n <- ncol(cor_mat)
  
  for(i in 1:(n-1)){
    for(j in (i+1):n){
      
      r <- cor_mat[i, j]
      
      if(!is.na(r) && abs(r) >= 0.8){
        
        edges <- rbind(edges, data.frame(
          Source = colnames(cor_mat)[i],
          Target = colnames(cor_mat)[j],
          Cor = r,
          Type = ifelse(r > 0, "positive", "negative")
        ))
      }
    }
  }
  
  write.csv(edges, paste0(name, "_edge_list.csv"), row.names = FALSE)
  
  return(edges)
}

edge_ck <- build_edge(cor_ck, "CK")
edge_mi <- build_edge(cor_mi, "MI")

# ================================
# 5. network
# ================================
g_ck <- graph_from_data_frame(edge_ck, directed = FALSE)
g_mi <- graph_from_data_frame(edge_mi, directed = FALSE)

# ================================
# 6. node指标
# ================================
get_node <- function(g, name){
  
  node <- data.frame(
    ASV = V(g)$name,
    degree = degree(g),
    betweenness = betweenness(g),
    closeness = closeness(g)
  )
  
  write.csv(node, paste0(name, "_node.csv"), row.names = FALSE)
  
  return(node)
}

node_ck <- get_node(g_ck, "CK")
node_mi <- get_node(g_mi, "MI")

# ================================
# 7. summary
# ================================
cat("\n===== 网络摘要 =====\n")

cat("CK ASV 节点:", vcount(g_ck), "\n")
cat("CK 边:", ecount(g_ck), "\n\n")

cat("MI ASV 节点:", vcount(g_mi), "\n")
cat("MI 边:", ecount(g_mi), "\n")
