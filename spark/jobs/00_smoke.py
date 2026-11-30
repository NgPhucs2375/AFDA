"""Smoke test giai đoạn 2: chứng minh Spark đọc được HDFS qua cụm standalone.

Chạy (từ thư mục spark/):
  docker compose exec spark-master /opt/spark/bin/spark-submit \
    --master spark://spark-master:7077 \
    --conf spark.driver.host=spark-master \
    --conf spark.executor.memory=512m \
    --conf spark.executor.cores=1 \
    /opt/spark/work-dir/jobs/00_smoke.py
"""
from pyspark.sql import SparkSession

SAMPLE = "hdfs://namenode:9000/data/raw/flights/flights_sample.csv"

spark = SparkSession.builder.appName("00-smoke-hdfs").getOrCreate()
spark.sparkContext.setLogLevel("WARN")

df = spark.read.option("header", True).option("inferSchema", True).csv(SAMPLE)

print(f"Spark version : {spark.version}")
print(f"Rows          : {df.count()}")
print(f"Columns       : {len(df.columns)}")
df.printSchema()
df.select("Origin", "Dest", "DepDelay", "ArrDelay").show(5, truncate=False)

spark.stop()
