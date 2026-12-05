# ============================================================
# 仅展示支持 CO2 / CH4 机制解释的功能属 (预指定, 验证性分析)
# 检验: Mann-Whitney U (wilcox.test), 未做FDR校正 (pre-specified genera)
# 出图: 离群点在显示时隐藏(检验仍用全部数据), y轴缩放到箱体范围
# 配色: CK = #F4BC2A (黄), MI = #42B76C (绿)
# 依赖: tidyverse, patchwork
# ============================================================
library(tidyverse)
library(patchwork)

## ---- 读入: 计数表(CH4) ----
load_counts <- function(ck_file, mi_file, map_file){
  map <- read_csv(map_file, show_col_types = FALSE); names(map)[1] <- "ASV"; map <- map %>% select(ASV, genus)
  one <- function(f){
    m <- read_csv(f, show_col_types = FALSE); names(m)[1] <- "ASV"
    s <- m %>% select(-ASV); s <- sweep(as.matrix(s), 2, colSums(s, na.rm=TRUE), "/"); s[is.na(s)] <- 0
    tibble(ASV = m$ASV) %>% bind_cols(as_tibble(s)) %>% left_join(map, by="ASV") %>%
      filter(!is.na(genus)) %>% group_by(genus) %>% summarise(across(where(is.numeric), sum), .groups="drop")
  }
  list(ck = one(ck_file), mi = one(mi_file))
}
## ---- 读入: 自带分类列的相对丰度表(CO2 co_node) ----
load_relab_tax <- function(ck_file, mi_file){
  one <- function(f){
    m <- read_csv(f, show_col_types = FALSE); names(m)[1] <- "ASV"
    bind_cols(genus = m$genus, m %>% select(starts_with("SRR"))) %>%
      group_by(genus) %>% summarise(across(where(is.numeric), sum), .groups="drop")
  }
  list(ck = one(ck_file), mi = one(mi_file))
}
## ---- 长表(%), 仅取指定属 ----
to_long <- function(dat, pick){
  bind_rows(
    dat$ck %>% filter(genus %in% pick) %>% pivot_longer(-genus, names_to="s", values_to="ra") %>% mutate(group="CK"),
    dat$mi %>% filter(genus %in% pick) %>% pivot_longer(-genus, names_to="s", values_to="ra") %>% mutate(group="MI")
  ) %>% mutate(ra = ra*100, group = factor(group, levels=c("CK","MI")))
}
## ---- 单属检验(全部数据) + 星号 ----
star <- function(p) if (is.na(p)) "NE" else ifelse(p<.001,"***", ifelse(p<.01,"**", ifelse(p<.05,"*","ns")))
test_one <- function(long, g){
  a <- long %>% filter(genus==g, group=="CK") %>% pull(ra)
  b <- long %>% filter(genus==g, group=="MI") %>% pull(ra)
  p <- tryCatch(wilcox.test(a,b)$p.value, error=function(e) NA)
  list(p=p, star=star(p))
}
## ---- 单属面板: 隐藏离群点, y轴缩放到须线 ----
panel <- function(long, g){
  d <- long %>% filter(genus==g)
  st <- test_one(d, g)
  uw <- max(sapply(split(d$ra, d$group), function(x){ s <- boxplot.stats(x)$stats; s[5] }), na.rm=TRUE) # 上须线
  ymax <- max(uw, 1e-6) * 1.12
  ggplot(d, aes(group, ra, fill=group)) +
    geom_boxplot(outlier.shape = NA, width=.62, linewidth=.4) +     # 不画离群点
    coord_cartesian(ylim = c(0, ymax)) +                            # 缩放, 检验未受影响
    annotate("text", x=1.5, y=ymax*0.94, label=st$star, size=5) +
    scale_fill_manual(values=c(CK="#F4BC2A", MI="#42B76C")) +
    labs(title=g, x=NULL, y="Relative abundance (%)") +
    theme_bw(base_size=11) +
    theme(legend.position="none", plot.title=element_text(face="italic", hjust=.5))
}

# ============================================================
# 读数据 (CH4 计数表; CO2 co_node)
# ============================================================
ch4 <- load_counts("asv_ck_genus_ch_con.csv","asv_mi_genus_ch_con.csv","sequence_genus_ch_con.csv")
co2 <- load_relab_tax("ck_co_node_genus_relative_abundance.csv","mi_co_node_genus_relative_abundance.csv")

# 仅保留支持机制解释的属
pick_ch4 <- c("Methylocystis","Methylocaldum","Methyloferula")  # CH4-associated genera
pick_co2 <- c("Rhizobium","Gaiella")                            # CO2-associated genera

L_ch4 <- to_long(ch4, pick_ch4)
L_co2 <- to_long(co2, pick_co2)

# 行: CH4 (3) / CO2 (2)
row_ch4 <- wrap_plots(lapply(pick_ch4, function(g) panel(L_ch4, g)), nrow=1)
row_co2 <- wrap_plots(lapply(pick_co2, function(g) panel(L_co2, g)), nrow=1)
fig <- (row_ch4 / row_co2) + plot_annotation(tag_levels = list(c("CH4","","","CO2","")))

ggsave("Fig_genus_boxplots_v2.pdf", fig, width=11, height=7)
ggsave("Fig_genus_boxplots_v2.png", fig, width=11, height=7, dpi=300)

# 打印检验结果(全部数据, 未校正)
cat("\n=== Mann-Whitney (uncorrected), full data ===\n")
for(g in pick_ch4){ r<-test_one(L_ch4,g); cat(sprintf("CH4 %-14s p=%.4f %s\n",g,r$p,r$star)) }
for(g in pick_co2){ r<-test_one(L_co2,g); cat(sprintf("CO2 %-14s p=%.4f %s\n",g,r$p,r$star)) }
cat("\nNote: outliers beyond whiskers are hidden in the plot only; tests use all data.\n")
