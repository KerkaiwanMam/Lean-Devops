#!/usr/bin/env bash
# ปิด lab และลบข้อมูลที่เก็บไว้ทั้งหมด
cd "$(dirname "$0")" && docker compose down -v
