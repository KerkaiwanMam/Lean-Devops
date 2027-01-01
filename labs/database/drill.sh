#!/usr/bin/env bash
# ซ้อมเหตุ "มีคนลบตารางผิด" แล้วกู้กลับ
#   ./drill.sh       รันทั้งเรื่อง (ล้างข้อมูลของ lab นี้ก่อนเริ่ม)
#   ./drill.sh down  ลบทุกอย่างของ lab นี้
cd "$(dirname "$0")" || exit 1
set -euo pipefail

dc() { docker compose --profile restore "$@"; }
sql() { dc exec -T "$1" psql -h 127.0.0.1 -U postgres -qAt -v ON_ERROR_STOP=1 -c "$2"; }
orders() { sql "$1" "SELECT count(*) FROM orders" 2> /dev/null || echo "ไม่มีตารางแล้ว"; }
say() { echo; echo "▶ $*"; }
wait_for() { for _ in $(seq 60); do "$@" > /dev/null 2>&1 && return 0; sleep 0.5; done; echo "รอนานเกินไป: $*" >&2; return 1; }

dc down --volumes > /dev/null 2>&1
[[ "${1:-}" != down ]] || exit 0

say "เปิด primary และ replica"
dc run --rm --no-deps --user root --entrypoint sh primary -c 'mkdir -p /backup/wal && chown -R postgres /backup' > /dev/null 2>&1
dc up --detach --wait --quiet-pull primary > /dev/null 2>&1
sql primary "CREATE TABLE orders (id serial PRIMARY KEY, note text); INSERT INTO orders (note) SELECT 'เช้า' FROM generate_series(1, 1000)"
dc up --detach replica > /dev/null 2>&1
wait_for sql replica "SELECT 1 FROM orders LIMIT 1"
echo "primary: $(orders primary)   replica: $(orders replica)"
if sql replica "INSERT INTO orders (note) VALUES ('x')" 2> /dev/null; then echo "ผิดคาด: replica เขียนได้" >&2; exit 1; fi
echo "เขียนลง replica ไม่ได้ ถูกต้องแล้ว"

say "backup ประจำวัน (ตอนนี้มี 1000 แถว)"
dc exec -T -u postgres primary pg_basebackup -h 127.0.0.1 -U postgres -D /backup/base
dc exec -T -u postgres primary pg_dump -U postgres -Fc -f /backup/orders.dump

say "มีคำสั่งซื้อเพิ่ม 500 หลัง backup"
sql primary "INSERT INTO orders (note) SELECT 'บ่าย' FROM generate_series(1, 500)"
sleep 1
good_time="$(sql primary "SELECT now()")"
sleep 1

say "มีคนรัน DROP TABLE ผิดเครื่อง"
sql primary "DROP TABLE orders"
sql primary "SELECT pg_switch_wal()" > /dev/null # ส่ง WAL ท่อนสุดท้ายเข้าที่เก็บ
sleep 2
echo "primary: $(orders primary)   replica: $(orders replica)   ← replica ไม่ใช่ backup"
[[ "$(orders replica)" == "ไม่มีตารางแล้ว" ]]

say "ทางที่ 1: กู้จาก pg_dump เมื่อเช้า"
sql primary "CREATE DATABASE from_dump"
dc exec -T -u postgres primary pg_restore -U postgres -d from_dump /backup/orders.dump
dumped="$(dc exec -T primary psql -U postgres -d from_dump -qAt -c 'SELECT count(*) FROM orders')"
echo "ได้ $dumped แถว หายไป $(( 1500 - dumped )) แถว"

say "ทางที่ 2: point-in-time recovery ไปที่ $good_time"
began=$SECONDS
TARGET_TIME="$good_time" dc up --detach restored > /dev/null 2>&1
wait_for sql restored "CREATE TEMP TABLE probe (id int)"
restored="$(orders restored)"
echo "ได้ $restored แถว ใช้เวลา $(( SECONDS - began )) วินาที"
[[ "$dumped" == 1000 && "$restored" == 1500 ]]
echo
echo "ลบ lab: ./drill.sh down"
