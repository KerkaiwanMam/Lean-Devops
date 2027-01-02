# AppRestarting

**หมายความว่า:** แอปเปิดใหม่ซ้ำ ๆ ใน 10 นาที ถ้ากำลัง deploy หลายรอบอยู่ ไม่ต้องทำอะไร

```bash
. ./lib.sh
logs '{service_name=~"links|checker"} |= "SIGKILL"' 3
```

- กราฟ Memory เป็นฟันเลื่อยไต่ถึง 256 MiB → memory รั่ว ย้อนเวอร์ชัน
- ไม่ใช่ → ดู log บรรทัดสุดท้ายก่อนปิด

`docker ps` อาจบอกว่า container ไม่เคยเปิดใหม่ เพราะตัวที่ถูกฆ่าคือ worker ข้างใน ไม่ใช่ตัวแม่
