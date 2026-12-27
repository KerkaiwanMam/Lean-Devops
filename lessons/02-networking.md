# บทที่ 2: Networking

**เป้าหมาย:** เมื่อมีคนบอกว่า "เข้าเว็บไม่ได้" ระบุได้ว่าเสียที่ชั้นไหน

## 2.1 เส้นทางของ request หนึ่งครั้ง

`https://example.com` ผ่านลำดับนี้ และไล่ปัญหาตามลำดับเดียวกัน:

1. **DNS** แปลงชื่อเป็น IP
2. **Routing** หาเส้นทางไปยัง IP นั้น
3. **TCP** เปิดการเชื่อมต่อไปที่ port 443
4. **TLS** ตรวจ certificate และเข้ารหัส
5. **HTTP** ส่ง request และรับ status code
6. **Proxy หรือ load balancer** ส่งต่อไปยังแอป

## 2.2 IP, CIDR และ port

- `10.0.0.0/16` มี 65,536 address ส่วน `/24` มี 256 ตัวเลขหลัง `/` ยิ่งมาก วงยิ่งเล็ก
- วงภายใน: `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`
- วงที่จะต่อถึงกันห้ามซ้อนกัน ต้องคิดตั้งแต่ตอนออกแบบ VPC (บท 6)
- `127.0.0.1` รับเฉพาะภายในเครื่อง ส่วน `0.0.0.0` รับทุก interface แอปใน container ที่ฟังแค่ `127.0.0.1` จะเข้าจากข้างนอกไม่ได้ นี่เป็นปัญหาที่พบบ่อยมาก

## 2.3 DNS

- `A` ชื่อ → IPv4, `AAAA` → IPv6, `CNAME` ชื่อ → ชื่อ, `TXT` ข้อความ มักใช้ยืนยันความเป็นเจ้าของ
- **TTL** คือเวลาที่คำตอบถูก cache ไว้ ก่อนย้ายระบบให้ลด TTL ล่วงหน้าอย่างน้อยเท่าค่า TTL เดิม

## 2.4 HTTP และ TLS

| อาการ | ความหมายที่พบบ่อย |
|---|---|
| `connection refused` | ถึงเครื่องแล้ว แต่ไม่มีอะไรฟัง port นั้น |
| `timeout` | ถูก firewall หรือ security group ทิ้ง หรือ route ผิด |
| `502` | proxy ติดต่อแอปไม่ได้ หรือได้คำตอบที่ใช้ไม่ได้ |
| `503` | ไม่มี backend ที่พร้อมรับงาน |
| `504` | แอปตอบช้าเกินเวลาที่ proxy รอ |

TLS ใช้ certificate ยืนยันว่า server เป็นเจ้าของชื่อนั้น สาเหตุที่พบบ่อยคือหมดอายุ ชื่อไม่ตรง หรือส่ง chain ไม่ครบ ควรต่ออายุอัตโนมัติผ่าน ACME เช่น [Let's Encrypt](https://letsencrypt.org/docs/)

## 2.5 ชุดเครื่องมือไล่ปัญหา

```bash
dig +short example.com
ip route get 1.1.1.1
nc -vz example.com 443
curl -v https://example.com
openssl s_client -connect example.com:443 -servername example.com </dev/null
ss -tlnp
```

`ss -tlnp` รันบนเครื่องปลายทาง เพื่อดูว่ามีอะไรฟังอยู่ที่ port ไหนและ address ไหน

## Lab

1. ติดตั้ง Nginx หรือ Caddy เป็น reverse proxy หน้า service จากบท 1
2. เปิด HTTPS ด้วย certificate ที่สร้างเองจาก [mkcert](https://github.com/FiloSottile/mkcert)
3. เปิด firewall (`ufw`) เฉพาะ 22, 80, 443 **อนุญาต 22 ก่อนเปิดใช้** มิฉะนั้นจะหลุดจากเครื่อง
4. **ทำให้พังทีละแบบ** แล้วจดอาการจาก `curl -v`: หยุดแอป, บล็อก port, ใส่ชื่อ host ผิด, ให้แอปฟังแค่ `127.0.0.1` แล้วเรียกจากเครื่องอื่น

**ผ่านเมื่อ** มีตาราง "อาการ → สาเหตุ → คำสั่งที่ใช้ยืนยัน" อย่างน้อย 4 แถวจากการทดลองเอง

## เช็กความเข้าใจ

1. `connection refused` กับ `timeout` บอกอะไรต่างกัน
2. ได้ 502 ควรตรวจอะไรเป็นอย่างแรก
3. จะย้าย server พรุ่งนี้ และ TTL ปัจจุบันคือ 24 ชั่วโมง ต้องทำอะไรวันนี้

<details><summary>เฉลย</summary>

1. refused แปลว่าถึงเครื่องแล้วแต่ไม่มีโปรแกรมฟังอยู่ ส่วน timeout แปลว่า packet หายกลางทาง
2. แอปหลัง proxy ยังรันอยู่ไหม และฟัง address กับ port ตรงกับที่ proxy ตั้งไว้หรือไม่
3. ลด TTL ตั้งแต่วันนี้ เพื่อให้ cache เก่าหมดอายุก่อนย้าย
</details>

## แหล่งเรียน

- [Cloudflare Learning Center](https://www.cloudflare.com/learning/): DNS, TLS, HTTP อธิบายพร้อมภาพ
- [MDN: HTTP](https://developer.mozilla.org/en-US/docs/Web/HTTP): อ้างอิง status code และ header

[← ก่อนหน้า](01-linux.md) · [ถัดไป: Git และ Python →](03-git-python.md)
