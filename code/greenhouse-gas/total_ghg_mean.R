library(grid)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Usage: Rscript total_ghg_mean.R WORKBOOK OUTPUT_PDF")
source_path <- args[1]
source_data <- readxl::read_excel(
  source_path, sheet = "Sheet1", range = readxl::cell_cols("AC")
)
lnrr <- as.numeric(source_data[[1]])
lnrr <- lnrr[is.finite(lnrr)]
result <- t.test(lnrr, mu = 0, conf.level = 0.95)
estimate <- unname(result$estimate)
ci <- unname(result$conf.int)
sample_label <- sprintf("n = %d, P = %.3f", length(lnrr), result$p.value)
stopifnot(length(lnrr) == 136L, all(ci > -0.05 & ci < 0.25))

# Positions in PDF points. Match the overall A–C content width without stretching type.
panel_width <- 521.5
panel_height <- 116
left <- 19.0
right <- 485.0
axis_y <- 34.0
mean_y <- 66.0
map_lnrr <- function(x) left + (x + 0.05) / 0.30 * (right - left)
pt <- function(x) unit(x, "bigpts")
black <- gpar(col = "#000000", lineend = "butt", lwd = 0.9)
label <- gpar(fontfamily = "Arial", fontsize = 9.96, col = "#000000")

grDevices::cairo_pdf(args[2], width = panel_width / 72,
                     height = panel_height / 72, family = "Arial", bg = "white")
grid.newpage()

grid.text("(D)", pt(left), pt(103), just = "left",
          gp = gpar(fontfamily = "Arial", fontsize = 11.064, fontface = "bold", col = "#000000"))
grid.text(sample_label, pt(right), pt(103), just = "right", gp = label)

grid.segments(pt(map_lnrr(0)), pt(axis_y), pt(map_lnrr(0)), pt(98),
              gp = gpar(col = "#000000", lty = "13", lwd = 0.9, lineend = "round"))
grid.segments(pt(map_lnrr(ci[1])), pt(mean_y), pt(map_lnrr(ci[2])), pt(mean_y), gp = black)
grid.segments(pt(map_lnrr(ci)), pt(mean_y - 6.0), pt(map_lnrr(ci)), pt(mean_y + 6.0), gp = black)
grid.circle(pt(map_lnrr(estimate)), pt(mean_y), r = pt(3.6),
            gp = gpar(col = "#000000", fill = "#FF8080", lwd = 0.9))

ticks <- c(-0.05, 0, 0.05, 0.10, 0.15, 0.20, 0.25)
grid.segments(pt(left), pt(axis_y), pt(right), pt(axis_y), gp = black)
grid.segments(pt(map_lnrr(ticks)), pt(axis_y), pt(map_lnrr(ticks)), pt(axis_y - 4), gp = black)
grid.text(sprintf("%.2f", ticks), pt(map_lnrr(ticks)), pt(axis_y - 11.5), gp = label)
grid.text("Effect size (lnRR, 95% CI)", pt((left + right) / 2), pt(9), gp = label)
invisible(dev.off())

message(sprintf("Mean lnRR %.6f, 95%% CI %.6f to %.6f", estimate, ci[1], ci[2]))
