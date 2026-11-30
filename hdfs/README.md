# HDFS bằng Docker — Đồ án 7 (PlantDelay)

Cụm HDFS tối giản để lưu dataset chuyến bay: **1 NameNode + 2 DataNode**, replication = 2
(Hadoop 3.2.1 trong container — lệnh `hdfs dfs` giống hệt lab Hadoop 3.4.2 của môn).

| Thành phần | Cổng host | Địa chỉ |
|---|---|---|
| NameNode Web UI | 9870 | http://localhost:9870 |
| HDFS RPC (fs.defaultFS) | 8020 | hdfs://localhost:8020 |
| DataNode 1 UI | 9864 | http://localhost:9864 |
| DataNode 2 UI | 9865 | http://localhost:9865 |

## 1. Khởi động

```bash
# Bật Docker Desktop trước, đợi icon cá voi hết xoay
cd hdfs
docker compose pull      # lần đầu ~1.5 GB
docker compose up -d
docker compose ps        # cả 3 service phải là running/healthy
```

Kiểm tra UI: mở http://localhost:9870 → tab **Datanodes** phải thấy **2 node In Service**.

## 2. Đưa dữ liệu lên HDFS

Thư mục `hdfs/data/` trên máy thật được mount vào NameNode tại `/data/host` (chỉ đọc).
Bỏ file CSV dataset vào đó rồi `put` lên HDFS.

> **Git Bash trên Windows:** phải tắt chuyển đổi đường dẫn trước khi chạy, nếu không
> `/data/...` sẽ bị đổi thành `C:\...` và báo `No FileSystem for scheme "C"`.
> Mở terminal mới thì phải export lại.

```bash
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'   # Git Bash / MSYS

docker compose exec namenode hdfs dfs -mkdir -p /data/raw/flights
docker compose exec namenode hdfs dfs -put -f /data/host/flights_sample.csv /data/raw/flights/
```

(PowerShell / CMD không cần export, chỉ Git Bash bị.)

## 2.2 Dataset thật — hybrid cho đề tài 7

| Nguồn | File | Trên máy thật | Trên HDFS |
|---|---|---|---|
| Kaggle 2009–2018 (zip 1.95 GB) | `2009.csv` … `2018.csv` | `data/kaggle/` | `/data/raw/kaggle/` |
| DataExpo 2008 (~234 MB, 2,39 triệu chuyến **1/1–30/4/2008**, có 5 cột nguyên nhân delay) | `2008.csv` | `data/dataexpo/` | `/data/raw/dataexpo/` |

> Lưu ý: kho Data Expo chính thức (Harvard Dataverse) chỉ phát hành 2008 từ **1/1 đến
> 30/4/2008** — bz2 39 MB / CSV 234 MB / 2,39 triệu dòng là **đúng bản chuẩn**, không phải
> tải lỗi (các năm 1987–2007 nặng 50–121 MB nén vì đủ 12 tháng). BTS không cho tải tự động
> bản đủ năm; nếu bắt buộc cần trọn 2008, tải tay tại transtats.bts.gov.

Tải:

- Kaggle: https://www.kaggle.com/datasets/yuanyuwendymu/airline-delay-and-cancellation-data-2009-2018
  (đăng nhập → Download → giải nén, được ngay 10 file CSV, không có thư mục con)
- DataExpo: https://stat-computing.org/dataexpo/2009/the-data.html → tải `2008.csv.bz2`, giải nén:

  ```bash
  cd data/dataexpo && bunzip2 -k 2008.csv.bz2
  ```

Nạp tất cả bằng một lệnh (script tự kiểm tra đúng cột, nạp, in nghiệm thu):

```bash
bash load_data.sh
```

## 3. Kiểm tra dữ liệu

```bash
docker compose exec namenode hdfs dfs -ls -h /data/raw/flights
docker compose exec namenode hdfs dfs -du -h /data/raw/flights
docker compose exec namenode hdfs dfs -cat /data/raw/flights/flights_sample.csv | head -3
# Xác nhận mỗi block có 2 bản sao nằm trên 2 DataNode khác nhau
docker compose exec namenode hdfs fsck /data/raw/flights -files -blocks -locations
```

## 4. Dừng / xóa

```bash
docker compose down        # dừng, GIỮ dữ liệu HDFS (named volume)
docker compose down -v     # dừng và XÓA SẠCH dữ liệu HDFS + format lại NameNode
```

## Lỗi thường gặp

- **`No FileSystem for scheme "C"`** → Git Bash đang chuyển `/data` thành `C:\data`;
  chạy `export MSYS_NO_PATHCONV=1` như mục 2.
- **Cổng 9000 bận (MinIO dự án khác)** → file compose đã map RPC ra host **8020**;
  client ngoài Docker dùng `hdfs://localhost:8020`.
- **`port is already allocated`** → cổng 9870/8020/9864 đang bị app khác dùng; tắt app đó
  hoặc đổi cổng trái trong `docker-compose.yml`.
- **NameNode UI mở không được ngay** → đợi ~30–60 s sau `up` (NameNode cần format lần đầu).
- **Datanodes tab trống** → `docker compose logs datanode1 --tail 50`, thường do chưa
  có mạng `hdfs-net` hoặc NameNode chưa healthy.
- **`hdfs: command not found`** → phải chạy qua `docker compose exec namenode hdfs ...`,
  không chạy trực tiếp trên Windows.
