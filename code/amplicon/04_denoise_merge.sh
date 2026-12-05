#!/usr/bin/env bash
set -euo pipefail
BASE=$(cd -- "${1:?Supply the FASTQ directory}" && pwd -P)
OUTDIR="$BASE/deblur_results"
mkdir -- "$OUTDIR"
for g in G4 G5; do

  case "$g" in
    G4) trim_len=220 ;;
    G5) trim_len=250 ;;
    *) echo "Unknown group: $g"; exit 1 ;;
  esac

  GROUP_DIR="${OUTDIR}/${g}"
  mkdir -- "$GROUP_DIR"
  MANIFEST="${GROUP_DIR}/manifest.tsv"
  DEMUX="${GROUP_DIR}/demux_${g}.qza"
  IMPORT_LOG="${GROUP_DIR}/import.log"
  DEBLUR_LOG="${GROUP_DIR}/deblur.log"

  REP_SEQS="${OUTDIR}/rep-seqs_${g}.qza"
  TABLE="${OUTDIR}/table_${g}.qza"
  STATS="${OUTDIR}/deblur-stats_${g}.qza"
  REP_SEQS_QZV="${OUTDIR}/rep-seqs_${g}.qzv"

  echo "=================================================="
  echo "Processing ${g}"
  echo "Group dir: ${GROUP_DIR}"
  echo "Trim length: ${trim_len}"
  echo "=================================================="

  lengths="${BASE}/mean_read_length_${g}.tsv"
  printf 'sample-id\tabsolute-filepath\n' > "$MANIFEST"
  while IFS=$'\t' read -r sample remaining; do
    [[ -n "$sample" ]] || continue
    fastq="$BASE/$sample.fastq.gz"
    [[ -f "$fastq" ]] || { echo "Missing $fastq" >&2; exit 1; }
    printf '%s\t%s\n' "$sample" "$fastq" >> "$MANIFEST"
  done < <(tail -n +2 "$lengths")
  
  file_count=$(tail -n +2 "${MANIFEST}" | wc -l | tr -d ' ')
  if [ "${file_count}" -eq 0 ]; then
    echo "No fastq.gz files found in ${GROUP_DIR}"
    exit 1
  fi

  qiime tools import \
    --type 'SampleData[SequencesWithQuality]' \
    --input-path "${MANIFEST}" \
    --input-format SingleEndFastqManifestPhred33V2 \
    --output-path "${DEMUX}" \
    2>&1 | tee "${IMPORT_LOG}"

  qiime deblur denoise-16S \
    --i-demultiplexed-seqs "${DEMUX}" \
    --p-left-trim-len 20 \
    --p-trim-length "${trim_len}" \
    --p-sample-stats \
    --o-representative-sequences "${REP_SEQS}" \
    --o-table "${TABLE}" \
    --o-stats "${STATS}" \
    2>&1 | tee "${DEBLUR_LOG}"

  qiime feature-table tabulate-seqs \
    --i-data "${REP_SEQS}" \
    --o-visualization "${REP_SEQS_QZV}"

  echo "Finished ${g}"
  echo

done

cd -- "$OUTDIR"
qiime feature-table merge \
  --i-tables table_G4.qza \
  --i-tables table_G5.qza \
  --o-merged-table merged_table.qza

qiime feature-table merge-seqs \
  --i-data rep-seqs_G4.qza \
  --i-data rep-seqs_G5.qza \
  --o-merged-data merged_representative_sequences.qza

qiime feature-table summarize \
  --i-table merged_table.qza \
  --o-visualization merged_table_summary.qzv
