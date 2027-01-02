# LinksErrorBudgetFast / LinksErrorBudgetSlow

**หมายความว่า:** ผู้ใช้ได้ 5xx จาก `links` มากพอที่งบ 30 วันจะหมดเร็วกว่ากำหนด
**ผลต่อผู้ใช้:** สร้างหรือเปิดลิงก์ไม่ได้บางส่วน

## 5 นาทีแรก

1. เปิด dashboard <http://localhost:3000/d/links> จดเวลาที่เส้น Errors เริ่มขึ้น
2. มีเส้นประ "เปลี่ยนเวอร์ชัน" ก่อนหน้านั้นไม่กี่นาทีไหม **มี → ย้อนเวอร์ชันนั้นก่อน แล้วค่อยหาสาเหตุ**
3. ไม่มี → ดูว่าพังที่ไหน

```bash
. ./lib.sh
q 'sum by (path, code)(rate(http_requests_total{service="links",code=~"5.."}[1m]))'
logs '{service_name="links"} | json | level="error" | msg!="request"' 5
```

| `reason` ใน log | ไปต่อที่ |
|---|---|
| `HTTPError` | `checker` ตอบผิดพลาด ดู log ของ checker ด้วย `trace_id` เดียวกัน |
| `ReadTimeout`, `ConnectionError` | `checker` ช้าหรือไม่อยู่ ดู [slow.md](slow.md) |
| `OutOfMemoryError` | Redis เต็ม: `docker compose exec redis redis-cli info memory` |

## แก้ไม่ได้ใน 15 นาที

ตามเจ้าของ service และประกาศสถานะ (ตอน 10.12)
