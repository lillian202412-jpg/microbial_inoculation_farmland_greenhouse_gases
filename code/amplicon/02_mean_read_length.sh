#!/usr/bin/env bash
set -euo pipefail
INPUT_DIR=${1:?Usage: bash 02_mean_read_length.sh fastq_directory}
OUTPUT_DIR="$INPUT_DIR"
[[ -d "$INPUT_DIR" ]] || { echo "Missing FASTQ directory" >&2; exit 1; }
OUTPUT_FILE="${OUTPUT_DIR}/mean_read_length_per_sample.tsv"

mkdir -p "${OUTPUT_DIR}"

printf 'SampleID\tMean_Read_Length\n' > "${OUTPUT_FILE}"

shopt -s nullglob
reads=("$INPUT_DIR"/*.fastq.gz)
(( ${#reads[@]} )) || { echo "No FASTQ files" >&2; exit 1; }

for f in "${reads[@]}"; do
    fname=$(basename "$f")
    sample=${fname%.fastq.gz}

    mean_len=$(gunzip -c "$f" | awk 'NR%4==2 {sum+=length($0); n++} END {if(n>0) printf "%.2f", sum/n; else print "NA"}')

    printf '%s\t%s\n' "$sample" "$mean_len" >> "${OUTPUT_FILE}"
done

shopt -u nullglob
