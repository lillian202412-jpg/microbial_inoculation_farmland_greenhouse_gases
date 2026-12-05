# Figure 4: environmental random-forest importance and selected mixed models.
# Input CSVs are produced from the source workbooks and contain no imputation.

args <- commandArgs(trailingOnly = TRUE)
rf_file <- if (length(args) >= 1) args[1] else "rf_environment_importance.csv"
data_file <- if (length(args) >= 2) args[2] else "env_mixed_data.csv"
stats_file <- if (length(args) >= 3) args[3] else "env_mixed_model_results.csv"
pred_file <- if (length(args) >= 4) args[4] else "env_mixed_model_predictions.csv"
output_file <- if (length(args) >= 5) args[5] else "Figure4_environmental_models.png"

rf <- read.csv(rf_file, check.names = FALSE, fileEncoding = "UTF-8-BOM")
dat <- read.csv(data_file, check.names = FALSE, fileEncoding = "UTF-8-BOM")
stats <- read.csv(stats_file, check.names = FALSE)
pred <- read.csv(pred_file, check.names = FALSE)

gas_colors <- c(CH4 = "#A81778", CO2 = "#86AEA9", N2O = "#EF3B33")
gas_titles <- c(CH4 = expression(CH[4]), CO2 = expression(CO[2]), N2O = expression(N[2]*O))

png(output_file, width = 13.8, height = 7.6, units = "in", res = 600, bg = "white")
par(family = "sans")

draw_strip <- function(label, tag) {
  u <- par("usr")
  rect(u[1], u[4] + 0.035 * diff(u[3:4]), u[2], u[4] + 0.16 * diff(u[3:4]),
       xpd = NA, col = "#C7BA82", border = "#666666", lwd = 0.8)
  text(u[1], u[4] + 0.095 * diff(u[3:4]), paste0("(", tag, ")"), adj = c(0, 0.5), xpd = NA, font = 2, cex = 1.08)
  text(mean(u[1:2]), u[4] + 0.095 * diff(u[3:4]), label, xpd = NA, cex = 1.05)
}

draw_rf <- function(gas, tag, fig) {
  par(fig = fig, mar = c(3.4, 4.8, 1.8, 0.8), mgp = c(2.0, 0.55, 0), tcl = -0.22, new = tag != "A")
  dd <- rf[rf$Gas == gas, ]
  dd <- dd[order(dd$IncMSE, decreasing = TRUE), ][1:5, ]
  dd <- dd[5:1, ]
  xmax <- max(dd$IncMSE) * 1.20
  bp <- barplot(dd$IncMSE, names.arg = dd$Variable, horiz = TRUE, las = 1,
                col = gas_colors[gas], border = NA, xlim = c(0, xmax), axes = FALSE,
                cex.names = 0.86, xlab = "%IncMSE", cex.lab = 0.92)
  axis(1, cex.axis = 0.78)
  box(col = "#666666", lwd = 0.8)
  text(dd$IncMSE + 0.018 * xmax, bp, sprintf("%.1f", dd$IncMSE), adj = 0, cex = 0.72)
  draw_strip(gas_titles[[gas]], tag)
}

draw_mixed <- function(variable, tag, fig, xlab) {
  par(fig = fig, mar = c(3.8, 4.6, 1.0, 1.0), mgp = c(2.2, 0.58, 0), tcl = -0.22, new = tag != "A")
  dd <- dat[dat$gas == "CH4", ]
  pp <- pred[pred$Gas == "CH4" & pred$Variable == variable, ]
  ss <- stats[stats$Gas == "CH4" & stats$Variable == variable, ][1, ]
  x <- dd[[variable]]
  y <- dd$response
  xr <- range(c(x, pp$predictor), finite = TRUE)
  yr <- range(c(y, pp$lower, pp$upper), finite = TRUE)
  plot(x, y, type = "n", xlab = xlab, ylab = "Hedges' g", xlim = xr, ylim = yr,
       cex.lab = 0.92, axes = FALSE)
  abline(h = 0, col = "#A8A8A8", lty = 2, lwd = 0.9)
  polygon(c(pp$predictor, rev(pp$predictor)), c(pp$lower, rev(pp$upper)),
          col = adjustcolor("#77A9D1", alpha.f = 0.28), border = NA)
  lines(pp$predictor, pp$fit, col = "#315CF5", lwd = 1.7)
  points(x, y, pch = 16, cex = 0.58, col = adjustcolor("#A81778", alpha.f = 0.70))
  axis(1, cex.axis = 0.78)
  axis(2, cex.axis = 0.78)
  box(col = "#777777", lwd = 0.8)
  p_text <- if (ss$P_value < 0.001) "P < 0.001" else sprintf("P = %.3f", ss$P_value)
  legend("topright", legend = c(expression(CH[4]), sprintf("n = %d", ss$N), p_text),
         bty = "n", text.font = c(1, 1, 1), cex = 0.84, y.intersp = 0.95)
  mtext(paste0("(", tag, ")"), side = 3, adj = 0, line = -1.0, font = 2, cex = 1.08)
}

draw_rf("CH4", "A", c(0.03, 0.335, 0.55, 0.95))
draw_rf("CO2", "B", c(0.355, 0.660, 0.55, 0.95))
draw_rf("N2O", "C", c(0.680, 0.985, 0.55, 0.95))
draw_mixed("SR", "D", c(0.15, 0.49, 0.07, 0.45), expression(paste("Mean solar radiation (W ", m^{-2}, ")")))
draw_mixed("Prec", "E", c(0.53, 0.87, 0.07, 0.45), "Cumulative precipitation (mm)")
dev.off()
