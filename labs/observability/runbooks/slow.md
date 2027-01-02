# LinksSlow

**หมายความว่า:** มากกว่า 5% ของ request ใช้เวลาเกิน 0.3 วินาที
**ผลต่อผู้ใช้:** หน้าเว็บอืด ถ้าเกิน 3 วินาทีผู้ใช้จะเห็นว่าล้มเหลว

1. มีการเปลี่ยนเวอร์ชันก่อนหน้านั้นไหม **มี → ย้อน**
2. Traffic พุ่งไหม พุ่ง → ดูว่าใครส่ง

```bash
. ./lib.sh
logq 'topk(3, sum by (client)(count_over_time({service_name="links"} | json | msg="request" [1m])))'
```

3. เปิด trace ที่ช้าหนึ่งอัน แถบที่ยาวที่สุดและไม่มีลูกคือตัวการ

```bash
traces '{ name=~"(GET|POST) /.*" && duration > 300ms }' 3
trace <เลข trace>
```

4. ทุก span สั้น แต่รวมแล้วนาน และ Saturation แตะ 7 → รอคิวหรือรอ lock อยู่ในแอปเอง เพิ่มจำนวน instance ชั่วคราว
