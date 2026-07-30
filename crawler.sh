#!/usr/bin/env bash
set -euo pipefail

# Configuration and Defaults
REPO_ROOT="."
OUT_DIR="./ai_dumps"
MAX_SIZE_MB=60
MAX_SIZE_BYTES=$((MAX_SIZE_MB * 1024 * 1024))

# Argument Parsing
while getopts "r:o:s:h" opt; do
    case $opt in
        r) REPO_ROOT="$OPTARG" ;;
        o) OUT_DIR="$OPTARG" ;;
        s) MAX_SIZE_MB="$OPTARG"; MAX_SIZE_BYTES=$((MAX_SIZE_MB * 1024 * 1024)) ;;
        h) exit 0 ;;
        \?) exit 1 ;;
    esac
done

REPO_ROOT=$(cd "$REPO_ROOT" && pwd)
mkdir -p "$OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)

processed_files=0
total_bytes=0
current_chunk_size=0
chunk_index=1

current_out_file=$(printf "%s/dump_part_%03d.txt" "$OUT_DIR" "$chunk_index")
> "$current_out_file"

cd "$REPO_ROOT"

# Removed -prune logic entirely.
# Using -path negation forces find to crawl everything but strictly ignore these paths.
find . -type f \
    ! -path "*/.git/*" \
    ! -path "*/build/*" \
    ! -path "*/.dart_tool/*" \
    ! -path "*/.idea/*" \
    ! -path "*/.vscode/*" \
    ! -path "*/Pods/*" \
    ! -path "*/.gradle/*" \
    ! -path "*/node_modules/*" \
    ! -path "*/.firebase/*" \
    ! -path "*/coverage/*" \
    -print0 | sort -z | while IFS= read -r -d '' file; do

    filename=$(basename "$file")

    # 1. Exclude unwanted generated files and binaries
    case "$filename" in
        *.g.dart|*.freezed.dart|*.mocks.dart|*.pb.dart|*.lock|*.class|*.jar|*.png|*.jpg|*.jpeg|*.gif|*.ico|*.ttf|*.woff|*.DS_Store)
            continue
            ;;
    esac

    # 2. Include only specified source file extensions
    case "$filename" in
        *.dart|*.yaml|*.json|*.md|*.xml|*.gradle|*.plist|*.arb|*.sh|*.sql|*.proto)
            ;;
        *)
            continue
            ;;
    esac

    rel_path="${file#./}"
    abs_path="$REPO_ROOT/$rel_path"

    # Print the file path being dumped to the terminal
    echo "Dumping: $rel_path"

    # Calculate size (handles GNU stat and BSD/macOS stat)
    if stat -c %s "$abs_path" >/dev/null 2>&1; then
        file_size=$(stat -c %s "$abs_path")
    else
        file_size=$(stat -f %z "$abs_path")
    fi

    ext="${filename##*.}"
    if [[ "$ext" == "$filename" ]]; then
        ext="text"
    fi

    projected_addition=$((file_size + 250))

    if (( current_chunk_size + projected_addition > MAX_SIZE_BYTES )) && (( current_chunk_size > 0 )); then
        chunk_index=$((chunk_index + 1))
        current_out_file=$(printf "%s/dump_part_%03d.txt" "$OUT_DIR" "$chunk_index")
        > "$current_out_file"
        current_chunk_size=0
    fi

    cat <<EOF >> "$current_out_file"
================================================================================
FILE: $abs_path
RELATIVE: $rel_path
LANGUAGE: $ext
SIZE: $file_size bytes
================================================================================
EOF

    cat "$abs_path" >> "$current_out_file"
    echo "" >> "$current_out_file"

    current_chunk_size=$((current_chunk_size + projected_addition))
    total_bytes=$((total_bytes + file_size))
    processed_files=$((processed_files + 1))
done

echo "--------------------------------------------------------------------------------"
echo "Generation Complete."
echo "Total files processed : $processed_files"
echo "Total bytes written   : $total_bytes"
echo "Total chunks created  : $chunk_index"
echo "Elapsed time          : ${SECONDS} seconds"
echo "Output location       : $OUT_DIR"