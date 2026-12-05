#!/usr/bin/env bash
# Download the supplied run accessions into a new analysis directory.
if (( $# != 2 )); then
    echo "Usage: bash 01_download.sh accession_list.txt new_run_directory" >&2
    exit 2
fi
list_dir=$(cd -- "$(dirname -- "$1")" && pwd -P) || exit 1
accession_list="$list_dir/$(basename -- "$1")"
[[ -s "$accession_list" ]] || { echo "Missing accession list" >&2; exit 1; }
mkdir -- "$2" || exit 1
cd -- "$2" || exit 1
set -u
mkdir -p fastq_data
mkdir -p sra_cache

# 创建不同类型的记录文件
large_files_log="large_files_skipped.txt"
download_failed_log="download_failed.txt"
unknown_size_log="unknown_size_skipped.txt"

# 初始化记录文件
echo "#大于100MB的文件记录 - $(date)" > "$large_files_log"
echo "#SRR_ID  文件大小(MB)跳过时机" >> "$large_files_log"
echo "" >> "$large_files_log"

echo "#下载失败的文件记录 - $(date)" > "$download_failed_log"
echo "#SRR_ID  失败原因" >> "$download_failed_log"
echo "" >> "$download_failed_log"

echo "#无法检测文件大小的记录 - $(date)" > "$unknown_size_log"
echo "#SRR_ID  说明" >> "$unknown_size_log"
echo "" >> "$unknown_size_log"

# 配置
THREADS=4  # pigz使用的线程数

# 读取SRR列表并计算总数
total_count=$(wc -l < "$accession_list")
current_count=0
skipped_existing=0
skipped_large=0
skipped_unknown_size=0
failed_download=0
success_count=0

echo "================================================"
echo "总共需要处理 $total_count 个文件"
echo "注意: 将跳过大于100MB的文件"
echo "压缩工具: pigz (使用 $THREADS 个线程)"
echo "================================================"

# 检查pigz是否安装
check_pigz() {
    if command -v pigz &> /dev/null; then
        echo "✓检测到 pigz，将使用并行压缩"
        return 0
    else
        echo "未检测到 pigz，将使用标准 gzip"
        return 1
    fi
}

# 压缩函数
compress_files() {
    if command -v pigz &> /dev/null; then
        pigz -p "$THREADS" "$@"
    else
        gzip "$@"
    fi
}

# 启动时检查 pigz
check_pigz

# 检查文件是否已经下载完成
check_file_exists() {
    local srr=$1
    if [ -f "fastq_data/${srr}.fastq.gz" ] || [ -f "fastq_data/${srr}_1.fastq.gz" ]; then
        return 0
    else
        return 1
    fi
}

# 修复后的文件大小检查函数（兼容macOS）
check_file_size_before_download() {
    local srr=$1
    
    echo "[$current_count/$total_count]检查 $srr 文件大小..."
    
    # 方法1: 使用 vdb-dump --info（修复版，兼容macOS）
    local vdb_output=$(vdb-dump --info "$srr" 2>/dev/null)
    
    # 从 "size   : 13,309,473" 这样的格式中提取数字
    local size_bytes=$(echo "$vdb_output" | grep "^size" | awk '{print $3}' | tr -d ',')
    
    if [ -n "$size_bytes" ] && [ "$size_bytes" -gt 0 ] 2>/dev/null; then
        local size_mb=$((size_bytes / 1024 / 1024))
        echo "[$current_count/$total_count]文件大小: ${size_mb}MB (${size_bytes} bytes)"
        
        if [ $size_mb -gt 100 ]; then
            echo "[$current_count/$total_count]文件超过100MB，跳过"
            echo -e "${srr}\t${size_mb}\tvdb-dump预检测" >> "$large_files_log"
            return 1
        else
            echo "[$current_count/$total_count]文件大小符合要求"
            return 0
        fi
    fi
    
    # 方法2: 使用 sra-stat（兼容macOS，不使用 -P 选项）
    if command -v sra-stat &> /dev/null; then
        local stat_output=$(sra-stat --quick --xml "$srr" 2>/dev/null)
        # 使用 sed 代替 grep -P
        size_bytes=$(echo "$stat_output" | sed -n 's/.*<Size value="\([0-9]*\)".*/\1/p' | head -1)
        
        if [ -n "$size_bytes" ] && [ "$size_bytes" -gt 0 ] 2>/dev/null; then
            local size_mb=$((size_bytes / 1024 / 1024))
            echo "[$current_count/$total_count]文件大小: ${size_mb}MB (sra-stat)"
            
            if [ $size_mb -gt 100 ]; then
                echo "[$current_count/$total_count]文件超过100MB，跳过"
                echo -e "${srr}\t${size_mb}\tsra-stat预检测" >> "$large_files_log"
                return 1
            else
                echo "[$current_count/$total_count]文件大小符合要求"
                return 0
            fi
        fi
    fi
    
    # 所有方法都失败
    echo "[$current_count/$total_count]无法预检查文件大小，将在下载过程中监控"
    return 0  # 继续下载，在过程中监控
}

# 主循环 - 修复：处理每行时去除空格和特殊字符
while IFS= read -r line || [ -n "$line" ]; do
    # 去除行首尾空格、制表符、回车换行等
    srr=$(echo "$line" | tr -d '[:space:]')
    
    # 跳过空行
    [ -z "$srr" ] && continue
    
    # 跳过注释行
    [[ "$srr" =~ ^# ]] && continue
    [[ "$srr" =~ ^(SRR|ERR|DRR)[0-9]+$ ]] || { echo "Invalid accession: $srr" >&2; exit 1; }
    
    current_count=$((current_count + 1))
    
    echo ""
    echo "================================================"
    echo "[$current_count/$total_count]处理 $srr"
    echo "================================================"
    
    # 1. 检查文件是否已存在
    if check_file_exists "$srr"; then
        echo "[$current_count/$total_count]文件已存在，跳过"
        skipped_existing=$((skipped_existing + 1))
        continue
    fi
    
    # 2. 检查文件大小
    check_file_size_before_download "$srr"
    size_check=$?
    
    if [ $size_check -eq 1 ]; then
        skipped_large=$((skipped_large + 1))
        continue
    fi
    
    # 3. 下载SRA文件
    echo "[$current_count/$total_count]开始下载..."
    prefetch "$srr" -O sra_cache/ &
    prefetch_pid=$!
    
    sra_file="sra_cache/$srr/$srr.sra"
    download_cancelled=false
    last_size=0
    stall_count=0
    
    # 监控下载过程中的文件大小
    while kill -0 $prefetch_pid 2>/dev/null; do
        sleep 2
        
        if [ -f "$sra_file" ]; then
            # macOS 兼容的 stat 命令
            if [[ "${OSTYPE:-}" == "darwin"* ]]; then
                file_size=$(stat -f%z "$sra_file" 2>/dev/null || echo 0)
            else
                file_size=$(stat -c%s "$sra_file" 2>/dev/null || echo 0)
            fi
            
            size_mb=$((file_size / 1024 / 1024))
            
            # 显示下载进度
            if [ $file_size -ne $last_size ]; then
                echo -ne "\r[$current_count/$total_count]已下载: ${size_mb}MB    "
                last_size=$file_size
                stall_count=0
            else
                stall_count=$((stall_count + 1))
            fi
            
            # 检查是否超过大小限制
            if [ $size_mb -gt 100 ]; then
                echo ""
                echo "[$current_count/$total_count]下载中检测到文件超过100MB (${size_mb}MB)，取消下载"
                kill "$prefetch_pid" 2>/dev/null
                wait $prefetch_pid 2>/dev/null
                rm -f -- "sra_cache/$srr/$srr.sra"
                echo -e "${srr}\t${size_mb}\t下载过程中检测" >> "$large_files_log"
                skipped_large=$((skipped_large + 1))
                download_cancelled=true
                break
            fi
            
            # 检查是否停滞（超过30秒没有变化）
            if [ $stall_count -gt 15 ]; then
                echo ""
                echo "[$current_count/$total_count]下载似乎停滞，但继续等待..."
                stall_count=0
            fi
        fi
    done
    
    echo ""  # 换行
    
    if [ "$download_cancelled" = true ]; then
        continue
    fi
    
    wait $prefetch_pid
    prefetch_exit=$?
    
    if [ $prefetch_exit -ne 0 ]; then
        echo "[$current_count/$total_count]prefetch下载失败 (退出码: $prefetch_exit)"
        echo -e "${srr}\tprefetch下载失败(退出码:$prefetch_exit)" >> "$download_failed_log"
        rm -f -- "sra_cache/$srr/$srr.sra"
        failed_download=$((failed_download + 1))
        continue
    fi
    
    # 下载完成后再次检查文件大小
    if [ -f "$sra_file" ]; then
        if [[ "${OSTYPE:-}" == "darwin"* ]]; then
            final_size=$(stat -f%z "$sra_file" 2>/dev/null || echo 0)
        else
            final_size=$(stat -c%s "$sra_file" 2>/dev/null || echo 0)
        fi
        
        final_mb=$((final_size / 1024 / 1024))
        
        if [ $final_mb -gt 100 ]; then
            echo "[$current_count/$total_count]最终文件大小 ${final_mb}MB 超过限制"
            echo -e "${srr}\t${final_mb}\t下载完成后检测" >> "$large_files_log"
            rm -f -- "sra_cache/$srr/$srr.sra"
            skipped_large=$((skipped_large + 1))
            continue
        fi
        
        echo "[$current_count/$total_count]下载完成: ${final_mb}MB"
    fi
    
    # 4. 转换为FASTQ
    echo "[$current_count/$total_count]转换为FASTQ格式..."
    fasterq-dump "$sra_file" -O fastq_data/ -e $THREADS 2>&1 | grep -v "^spots"
    
    if [ ${PIPESTATUS[0]} -ne 0 ]; then
        echo "[$current_count/$total_count]  fasterq-dump转换失败"
        echo -e "${srr}\tfasterq-dump转换失败" >> "$download_failed_log"
        rm -f -- "fastq_data/$srr.fastq" "fastq_data/${srr}_1.fastq" "fastq_data/${srr}_2.fastq"
        rm -f -- "sra_cache/$srr/$srr.sra"
        failed_download=$((failed_download + 1))
        continue
    fi
    
    # 5. 使用 pigz 并行压缩文件
    echo "[$current_count/$total_count]压缩文件 (使用 $THREADS 线程)..."
    
    # 检查是否有fastq文件
    converted=()
    for fastq in "fastq_data/$srr.fastq" "fastq_data/${srr}_1.fastq" "fastq_data/${srr}_2.fastq"; do
        [[ ! -f "$fastq" ]] || converted+=("$fastq")
    done
    if (( ${#converted[@]} == 0 )); then
        echo "[$current_count/$total_count]  未找到FASTQ文件"
        echo -e "${srr}\t未生成FASTQ文件" >> "$download_failed_log"
        rm -f -- "sra_cache/$srr/$srr.sra"
        failed_download=$((failed_download + 1))
        continue
    fi
    
    # 使用 pigz 或 gzip 压缩
    compress_files "${converted[@]}"
    
    if [ $? -ne 0 ]; then
        echo "[$current_count/$total_count]压缩失败"
        echo -e "${srr}\t压缩失败" >> "$download_failed_log"
        rm -f -- "fastq_data/$srr.fastq.gz" "fastq_data/${srr}_1.fastq.gz" "fastq_data/${srr}_2.fastq.gz"
        rm -f -- "sra_cache/$srr/$srr.sra"
        failed_download=$((failed_download + 1))
        continue
    fi
    
    # 删除_2.fastq.gz（如果是双端测序）
    if [ -f "fastq_data/${srr}_2.fastq.gz" ]; then
        rm "fastq_data/${srr}_2.fastq.gz"
        echo "[$current_count/$total_count]已删除 ${srr}_2.fastq.gz"
    fi
    
    # 清理SRA文件
    rm -f -- "sra_cache/$srr/$srr.sra"
    
    echo "[$current_count/$total_count]  完成"
    success_count=$((success_count + 1))
    
    # 显示进度统计
    if [ $((current_count % 10)) -eq 0 ]; then
        echo ""
        echo "--- 进度统计 ---"
        echo "已处理: $current_count/$total_count"
        echo "成功: $success_count | 已存在: $skipped_existing | 超大: $skipped_large | 失败: $failed_download"
        echo "----------------"
    fi
    
done < "$accession_list"

# 清理临时目录
# Keep partial-download diagnostics in the run directory.

# 输出统计信息
echo ""
echo "================================================"
echo "所有任务完成！"
echo "================================================"
echo "总计: $total_count 个文件"
echo "成功处理: $success_count 个"
echo "已存在跳过: $skipped_existing 个"
echo "大文件跳过: $skipped_large 个 (>100MB)"
echo "无法检测大小: $skipped_unknown_size 个"
echo "下载/转换失败: $failed_download 个"
echo "================================================"

# 显示详细信息
if [ $skipped_large -gt 0 ]; then
    echo ""
    echo "大文件列表 (已保存至: $large_files_log)"
    echo "------------------------------------------------"
    tail -n +4 "$large_files_log" | awk -F'\t' '{printf "  - %-15s %10s  (%s)\n", $1, $2"MB", $3}'
fi

if [ $failed_download -gt 0 ]; then
    echo ""
    echo "下载失败列表 (已保存至: $download_failed_log)"
    echo "------------------------------------------------"
    tail -n +4 "$download_failed_log" | awk -F'\t' '{printf "  - %-15s %s\n", $1, $2}'
fi

if [ $skipped_unknown_size -gt 0 ]; then
    echo ""
    echo "无法检测大小列表 (已保存至: $unknown_size_log)"
    echo "------------------------------------------------"
    tail -n +4 "$unknown_size_log" | awk -F'\t' '{printf "  - %-15s %s\n", $1, $2}'
fi

echo ""
echo "输出文件位置: fastq_data/"
echo ""
(( failed_download == 0 ))
