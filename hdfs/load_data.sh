#!/usr/bin/env bash
# Nạp dataset hybrid lên HDFS: 2009-2018 (Kaggle) + 2008 (DataExpo, có cột nguyên nhân delay).
# Chạy từ thư mục hdfs/:  bash load_data.sh
set -euo pipefail
cd "$(dirname "$0")"

# Git Bash trên Windows sẽ đổi /data/... thành C:\... nếu không tắt
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'

die()  { echo "LỖI: $*" >&2; exit 1; }
step() { echo; echo "== $* =="; }

step "1/4 Kiểm tra file trên máy"
ls data/kaggle/*.csv >/dev/null 2>&1 \
  || die "chưa có CSV trong data/kaggle/ (đặt 2009.csv ... 2018.csv vào đó)"
[ -f data/dataexpo/2008.csv ] \
  || die "thiếu data/dataexpo/2008.csv (giải nén 2008.csv.bz2 vào đó)"

head -1 data/dataexpo/2008.csv | grep -q 'CarrierDelay' \
  || die "2008.csv không có cột CarrierDelay — nhầm file?"
first_kaggle=$(ls data/kaggle/*.csv | head -1)
head -1 "$first_kaggle" | grep -q 'FL_DATE' \
  || die "$first_kaggle không phải CSV BTS (thiếu cột FL_DATE) — kiểm tra lại"

echo "OK: $(ls data/kaggle/*.csv | wc -l) file Kaggle, 2008.csv $(du -h data/dataexpo/2008.csv | cut -f1)"

step "2/4 Nạp 2009-2018 lên /data/raw/kaggle"
docker compose exec -T namenode hdfs dfs -mkdir -p /data/raw/kaggle /data/raw/dataexpo
for f in data/kaggle/*.csv; do
  name=$(basename "$f")
  echo "-- $name ($(du -h "$f" | cut -f1))"
  docker compose exec -T namenode hdfs dfs -put -f "/data/host/kaggle/$name" /data/raw/kaggle/
done

step "3/4 Nạp 2008 lên /data/raw/dataexpo"
docker compose exec -T namenode hdfs dfs -put -f /data/host/dataexpo/2008.csv /data/raw/dataexpo/

step "4/4 Nghiệm thu"
docker compose exec -T namenode hdfs dfs -ls -h /data/raw/kaggle
docker compose exec -T namenode hdfs dfs -ls -h /data/raw/dataexpo
echo "-- Tổng dung lượng logic (nhân 2 vì replication = 2):"
docker compose exec -T namenode hdfs dfs -du -s -h /data/raw
docker compose exec -T namenode hdfs fsck /data/raw 2>/dev/null | tail -3
