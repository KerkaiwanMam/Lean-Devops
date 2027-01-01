#!/bin/sh
# รันครั้งเดียวตอนสร้าง database: อนุญาตให้ replica ต่อเข้ามา
echo "host replication all all trust" >> "$PGDATA/pg_hba.conf"
