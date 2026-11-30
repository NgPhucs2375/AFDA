# Spark — Giai đoạn 2 (làm sạch + thống kê) cho đồ án 7

Cụm Spark standalone **1 master + 2 worker**, dùng chung mạng Docker với cụm HDFS
(`plantdelay-hdfs_hdfs-net`), đọc/ghi HDFS qua `hdfs://namenode:9000`.

| Thành phần | Cổng host | Địa chỉ |
|---|---|---|
| Spark Master UI | 8080 | http://localhost:8080 |
| Worker 1 / 2 UI | 8081 / 8082 | http://localhost:8081, :8082 |
| Cluster RPC | 7077 | spark://localhost:7077 |
| App UI (job đang chạy) | 4040 | http://localhost:4040 |

## Thứ tự khởi động (quan trọng)

```bash
cd ../hdfs && docker compose up -d    # 1. HDFS phải chạy trước (tạo network + namenode)
cd ../spark && docker compose up -d   # 2. Spark join vào network đó
```

Kiểm tra: http://localhost:8080 phải thấy **2 workers ALIVE**.

## Chạy job

```bash
docker compose exec spark-master /opt/spark/bin/spark-submit \
  --master spark://spark-master:7077 \
  --conf spark.driver.host=spark-master \
  --conf spark.executor.memory=512m \
  --conf spark.executor.cores=1 \
  --conf spark.sql.shuffle.partitions=4 \
  /opt/spark/work-dir/jobs/00_smoke.py
```

- `spark.driver.host=spark-master` là bắt buộc: driver nằm trong container, executor
  phải gọi ngược lại được (client mode).
- Job đặt trong `jobs/` được mount vào `/opt/spark/work-dir/jobs` (chỉ đọc).

## Giới hạn RAM (máy 7.4 GB, Docker VM ~3.5 GB)

HDFS chiếm ~0.9 GB; Spark chỉ còn ~2 GB. Vì vậy:

- Giữ `spark.executor.memory=512m`, `--cores 2 --memory 1g` cho mỗi worker.
- Job lớn: `select` cột cần dùng sớm, `repartition(n)` hợp lý, tránh `collect()` toàn bộ.
- Đừng chạy job 60 triệu dòng với `spark.sql.shuffle.partitions` mặc định (200) — sẽ tràn.

## Các job giai đoạn 2 (bạn tự viết trong `jobs/`)

| File đề xuất | Nội dung |
|---|---|
| `01_clean.py` | Đọc `/data/raw/kaggle/*.csv` + `/data/raw/dataexpo/2008.csv`; chuẩn hóa: `FL_DATE` + `CRS_DEP_TIME`/`DEP_TIME` (HHMM) → timestamp; chuyến hủy (`CANCELLED=1`) thì `ARR_DELAY`/`ARR_TIME` là null hợp lệ — tách riêng, không drop; lọc khoảng ngày hợp lệ; ghi Parquet sạch vào `/data/clean/flights/` |
| `02_aggregate.py` | Từ Parquet sạch: tỷ lệ trễ (>15 phút) theo hãng / sân bay đi-đến / tháng-mùa; delay trung bình theo tuyến; nguyên nhân delay từ 2008 (5 cột cause); ghi kết quả Parquet/CSV vào `/data/analytics/` |
| `03_model.py` | (sau) huấn luyện dự đoán trễ bằng Spark MLlib |

Đọc Parquet từ HDFS: `spark.read.parquet("hdfs://namenode:9000/data/clean/flights/")`.

## Lỗi thường gặp

- **`Connection refused` tới namenode** → HDFS chưa chạy hoặc Spark lên trước; chạy lại `docker compose up -d`.
- **`networks.hdfs-net ... not found`** → cụm HDFS chưa từng được tạo (hoặc đã `down` xóa network); lên HDFS trước.
- **`Caused by: java.net.UnknownHostException: spark-master`** ở executor → thiếu `--conf spark.driver.host=spark-master`.
- **Container bị kill (OOM)** → giảm `spark.executor.memory`, bớt partition, hoặc dừng bớt container project khác.
- **`hdfs: command not found`** → lệnh HDFS phải chạy trong container `namenode`, không phải máy Windows.
