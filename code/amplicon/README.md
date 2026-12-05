# Processing the soil 16S rRNA reads

These scripts process single-end reads and the forward reads of paired-end libraries for the amplicon dataset in section 2.6.2. They produce a merged ASV table and its representative sequences.

## Inputs and software

Supply one NCBI SRA run accession per line in `accessions.txt`. To reproduce the manuscript cohort, use the study's complete list of run accessions. Bash, the SRA Toolkit (`vdb-dump`, `sra-stat`, `prefetch`, `fasterq-dump`), pigz or gzip, and base R are required. The manuscript reports QIIME 2 version 2024.2.0 with Deblur and the feature-table plugin.

## Run

From this directory, in a Unix shell with the required tools on the path:

```sh
bash 01_download.sh accessions.txt sequencing-run
bash 02_mean_read_length.sh sequencing-run/fastq_data
Rscript 03_group_read_lengths.R sequencing-run/fastq_data
bash 04_denoise_merge.sh sequencing-run/fastq_data
```

The first command creates a new run directory and records size exclusions and download failures there. The original size filter compares the integer part of the archive size in MiB with 100 at the size checks. Conversion uses four threads. Mean read length determines group membership. G4 contains samples with a mean length of at least 220 and below 250 bp. G5 contains samples with a mean length of at least 250 bp. The two groups are imported through Phred33 single-end manifests. Deblur uses a left trim of 20 bp and trim lengths of 220 and 250 bp, respectively.

Outputs under `sequencing-run/fastq_data/deblur_results/` include `merged_table.qza`, `merged_representative_sequences.qza` and `merged_table_summary.qzv`. The export adapts the input paths to a user-supplied directory and writes manifests pointing to the original FASTQ files.

## Taxonomy and subsequent analysis

The manuscript reports an RDP classifier for genus assignment. The available project scripts instead invoke a SILVA classifier, so the RDP classification step remains unavailable in this release. Downstream community analyses use separately prepared input tables. See [community analyses](../community/).
