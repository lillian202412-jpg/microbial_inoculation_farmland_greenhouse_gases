args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Supply the FASTQ directory containing the length table")
input_dir <- args[[1L]]
# 读取数据
df <- read.table(
    file.path(input_dir, "mean_read_length_per_sample.tsv"),
    header = TRUE,
    sep = "\t",
    stringsAsFactors = FALSE,
    check.names = FALSE
)

# 按 Mean_Read_Length 分区
df$group <- NA
df$group[df$Mean_Read_Length < 170] <- "G1"
df$group[df$Mean_Read_Length >= 170 & df$Mean_Read_Length < 200] <- "G2"

df$group[df$Mean_Read_Length >= 200 & df$Mean_Read_Length < 220] <- "G3"

df$group[df$Mean_Read_Length >= 220 & df$Mean_Read_Length < 250] <- "G4"

df$group[df$Mean_Read_Length >= 250] <- "G5"

# 确认分组数量
print(table(df$group, useNA = "ifany"))


# 按 group 拆分并导出完整 TSV
groups <- c("G1", "G2", "G3", "G4", "G5")

for (g in groups) {
    sub_df <- df[which(df$group == g), , drop = FALSE]
    if (nrow(sub_df) == 0) next
    
    out_file <- file.path(input_dir, paste0("mean_read_length_", g, ".tsv"))
    
    write.table(
        sub_df,
        file = out_file,
        sep = "\t",
        row.names = FALSE,
        quote = FALSE
    )
}
