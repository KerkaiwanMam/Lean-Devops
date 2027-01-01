# โจทย์ซ่อม container 6 ข้อ

แต่ละข้อมีอาการให้ หาสาเหตุเอง แก้ แล้วค่อยเทียบกับโฟลเดอร์ `solution` ตั้งเวลาข้อละ 10 นาที จดว่าใช้คำสั่งอะไรหาเจอ

## 1. ไฟล์มีอยู่แต่บอกว่าไม่เจอ

```bash
docker build -t drill 1-not-found && docker run --rm drill
```

ขึ้น `no such file or directory` ทั้งที่ `COPY` ผ่าน

<details><summary>คำใบ้</summary>ดูตัวอักษรท้ายบรรทัดแรกด้วย <code>cat -A 1-not-found/start.sh</code></details>

<details><summary>เฉลย</summary>

ไฟล์ขึ้นบรรทัดแบบ Windows (CRLF) ระบบจึงหาโปรแกรมชื่อ `/bin/sh\r` แก้เป็น LF และป้องกันด้วย `.gitattributes` ที่มี `*.sh text eol=lf`
</details>

## 2. เปิดอยู่แต่เข้าเว็บไม่ได้

```bash
docker build -t drill 2-unreachable && docker run --rm -p 127.0.0.1:8000:8000 drill
curl http://127.0.0.1:8000/
```

<details><summary>คำใบ้</summary>แอปฟังที่ address ไหน</details>

<details><summary>เฉลย</summary>

ฟังที่ `127.0.0.1` ซึ่งคือตัว container เอง เปลี่ยนเป็น `0.0.0.0`
</details>

## 3. หยุดช้า 10 วินาที

```bash
docker build -t drill 3-slow-stop && docker run -d --name drill3 drill
time docker stop drill3; docker inspect -f '{{.State.ExitCode}}' drill3; docker rm drill3
```

แอปเขียนรับ `SIGTERM` ไว้แล้ว แต่ไม่เคยพิมพ์ว่ากำลังปิด

<details><summary>คำใบ้</summary>ใครคือ PID 1</details>

<details><summary>เฉลย</summary>

`start.sh` เป็น PID 1 และไม่ส่งสัญญาณต่อ ใช้ `exec python /app.py` ให้แอปแทนที่ shell
</details>

## 4. เขียนไฟล์ไม่ได้

```bash
docker build -t drill 4-permission && docker run --rm drill
```

<details><summary>คำใบ้</summary>ใครเป็นเจ้าของ <code>/data</code></details>

<details><summary>เฉลย</summary>

`/data` เป็นของ root แต่รันเป็น 10001 สร้างโฟลเดอร์และ `chown` ใน Dockerfile ก่อน `USER`
</details>

## 5. ต่อ database ไม่ได้

```bash
cd 5-cannot-connect && docker compose up -d && docker compose logs client; docker compose down
```

มีมากกว่าหนึ่งสาเหตุ

<details><summary>คำใบ้</summary><code>localhost</code> คือใคร และสอง service อยู่วงเดียวกันไหม</details>

<details><summary>เฉลย</summary>

1. ใช้ `localhost` แทนชื่อ `db`
2. อยู่คนละ network
3. ไม่ได้รอให้ database พร้อม
</details>

## 6. ความลับหลุด

```bash
docker build --build-arg API_TOKEN=my-secret -t drill 6-leaked-secret
```

รันได้ปกติ แต่คนที่ได้ image ไปอ่าน token ได้ พิสูจน์ให้เห็น แล้วแก้

<details><summary>คำใบ้</summary><code>docker history --no-trunc drill</code></details>

<details><summary>เฉลย</summary>

ค่าของ `ARG` ถูกบันทึกในประวัติของ layer ใช้ `RUN --mount=type=secret` แทน
</details>

---

`./check.sh` ตรวจว่าโจทย์ทุกข้อพังตามที่ตั้งใจและเฉลยใช้ได้จริง
