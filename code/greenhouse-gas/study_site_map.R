# 如尚未安装所需包，可先运行：
# install.packages(c("readxl", "dplyr", "ggplot2", "sf", "ggspatial",
#                    "patchwork", "rnaturalearth", "rnaturalearthdata"))

library(readxl)
library(dplyr)
library(ggplot2)
library(sf)
library(ggspatial)
library(patchwork)
library(rnaturalearth)
library(rnaturalearthdata)

# ====================== 0. 文件路径和统一参数 ======================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Usage: Rscript study_site_map.R WORKBOOK OUTPUT_PNG")
excel_file <- args[1]
output_file <- args[2]

# 经纬度刻度与底部图例统一使用同一个字号
label_size <- 11

# 图例和饼图的类别顺序
category_order <- c("AMF", "Bacteria", "Fungi", "Mixed")

cat_colors <- c(
  "AMF"      = "#2CA02C",
  "Bacteria" = "#1F77B4",
  "Fungi"    = "#FF7F0E",
  "Mixed"    = "#D62728"
)

# ====================== 1. 数据读取与清理 ======================
df <- read_excel(excel_file, sheet = "Sheet1")

# 前5列依次为：编号、地点、纬度、经度、接种类型
names(df)[1:5] <- c("number", "location", "lat", "lon", "category")

df <- df %>%
  mutate(
    lat = as.numeric(lat),
    lon = as.numeric(lon),
    temp = ifelse(abs(lon) > 180 | abs(lat) > 90, lat, lon),
    lat = ifelse(abs(lon) > 180 | abs(lat) > 90, lon, lat),
    lon = temp,
    category = toupper(trimws(as.character(category))),
    category = case_when(
      category == "B" ~ "Bacteria",
      category == "A" ~ "AMF",
      category == "F" ~ "Fungi",
      category == "M" ~ "Mixed",
      TRUE ~ NA_character_
    ),
    category = factor(category, levels = category_order)
  ) %>%
  select(-temp) %>%
  filter(
    !is.na(lon), !is.na(lat), !is.na(category),
    between(lon, -180, 180), between(lat, -90, 90)
  )

print(table(df$category, useNA = "ifany"))

# ====================== 2. 世界地图 ======================
world <- ne_countries(scale = "medium", returnclass = "sf")
points_sf <- st_as_sf(df, coords = c("lon", "lat"), crs = 4326)

p_map <- ggplot() +
  geom_sf(data = world, fill = "grey92", color = NA) +

  # 地图样点改为空心圆：fill = NA；颜色仍表示接种类型
  geom_sf(
    data = points_sf,
    aes(color = category),
    shape = 21,
    fill = NA,
    size = 4.5,
    stroke = 1.05,
    alpha = 0.90
  ) +

  scale_color_manual(
    values = cat_colors,
    breaks = category_order,
    drop = FALSE,
    name = "Inoculant Type"
  ) +

  coord_sf(
    xlim = c(-180, 180),
    ylim = c(-60, 80),
    expand = FALSE
  ) +

  # 缩小指南针；原比例尺 annotation_scale() 已删除
  annotation_north_arrow(
    location = "tr",
    which_north = "true",
    height = grid::unit(0.90, "cm"),
    width = grid::unit(0.90, "cm"),
    pad_x = grid::unit(0.25, "cm"),
    pad_y = grid::unit(0.20, "cm"),
    style = north_arrow_fancy_orienteering()
  ) +

  labs(x = NULL, y = NULL) +

  guides(
    color = guide_legend(
      override.aes = list(shape = 21, fill = NA, size = 4.0, stroke = 1.05),
      title.position = "left",
      title.hjust = 0.5,
      nrow = 1,
      byrow = TRUE
    )
  ) +

  theme_minimal(base_size = label_size) +
  theme(
    axis.text.x = element_text(size = label_size, color = "grey25"),
    axis.text.y = element_text(size = label_size, color = "grey25"),

    # 最下面的图例标题和类别文字与经纬度字号一致
    legend.position = "bottom",
    legend.justification = "center",
    legend.direction = "horizontal",
    legend.title = element_text(size = label_size, color = "black"),
    legend.text = element_text(size = label_size, color = "black"),
    legend.key.width = grid::unit(0.55, "cm"),
    legend.key.height = grid::unit(0.45, "cm"),
    legend.spacing.x = grid::unit(0.12, "cm"),
    legend.margin = margin(t = 4, r = 0, b = 0, l = 0),

    panel.grid.major = element_line(
      color = "grey80", linetype = "dashed", linewidth = 0.25
    ),
    panel.grid.minor = element_blank(),
    panel.background = element_rect(fill = "#C6E0FF", color = NA),
    plot.background = element_rect(fill = "white", color = NA),
    plot.margin = margin(t = 4, r = 4, b = 2, l = 4)
  )

# ====================== 3. 左下角饼图 ======================
pie_data <- df %>%
  count(category, .drop = FALSE) %>%
  filter(n > 0) %>%
  mutate(perc = n / sum(n) * 100)

p_pie <- ggplot(pie_data, aes(x = 1, y = perc, fill = category)) +
  geom_col(width = 1, color = "white", linewidth = 0.45) +
  coord_polar(theta = "y") +
  scale_fill_manual(
    values = cat_colors,
    breaks = category_order,
    drop = FALSE
  ) +
  xlim(0.5, 1.5) +
  theme_void() +
  theme(
    legend.position = "none",
    panel.background = element_rect(fill = NA, color = NA),
    plot.background = element_rect(fill = NA, color = NA),
    plot.margin = margin(0, 0, 0, 0)
  )

# ====================== 4. 合并、显示并保存 ======================
# 饼图嵌入地图左下角；四个数分别控制左、下、右、上位置
p_final <- p_map +
  inset_element(
    p_pie,
    left = 0.035,
    bottom = 0.075,
    right = 0.205,
    top = 0.420,
    align_to = "panel",
    clip = TRUE
  )

print(p_final)
