# Lab Observability

แอปสอง service พร้อมผู้ใช้จำลอง และระบบเก็บ metric, log, trace ครบชุด ใช้กับ[บทที่ 10](../../lessons/10-observability-sre.md) ไม่มีค่าใช้จ่าย

**ต้องมี:** Docker กับ Compose, `curl`, `jq`, `python3` และ memory ว่างราว 2 GB (ส่วน Kubernetes ใช้ราว 4 GB, `kind`, `kubectl`, `helm`)

```bash
./up.sh
```

| หน้า | ที่อยู่ |
|---|---|
| Dashboard | <http://localhost:3000/d/links> |
| Prometheus | <http://localhost:9090> |
| Alertmanager | <http://localhost:9093> |
| ข้อความที่ส่งถึงเวร | <http://localhost:8090> |
| แอป | <http://localhost:8080/recent> |

ทุก port เปิดเฉพาะ `127.0.0.1` เพราะ Grafana ใน lab ไม่ต้อง login **อย่านำ `compose.yaml` นี้ไปเปิดบน server**

## ถามจาก terminal

```bash
. ./lib.sh
```

| คำสั่ง | ได้อะไร |
|---|---|
| `q '<PromQL>'` | ผลจาก Prometheus |
| `logs '<LogQL>' [จำนวน]` | log ล่าสุดจาก Loki |
| `logq '<LogQL>'` | LogQL ที่ให้ผลเป็นตัวเลข |
| `traces '<TraceQL>' [จำนวน]` | รายการ trace จาก Tempo |
| `trace <เลข>` | วาด trace หนึ่งอัน |
| `alerts`, `pager` | alert ที่ดังอยู่, ข้อความที่ถึงเวร |

## ไฟล์

| ไฟล์ | ทำอะไร | ตอน |
|---|---|---|
| `app/telemetry.py` | ทำให้แอปส่ง metric, log, trace | 10.2, 10.5, 10.6 |
| `app/links.py`, `checker.py`, `users.py` | แอป, service ที่ถูกเรียก, ผู้ใช้จำลอง | 10.1 |
| `prometheus/prometheus.yml` | ดึง metric จากไหน | 10.2 |
| `grafana/` | แหล่งข้อมูลและ dashboard เป็นไฟล์ | 10.4 |
| `collector.yaml`, `loki.yaml`, `tempo.yaml` | เส้นทางของ log กับ trace | 10.5, 10.6 |
| `prometheus/rules/` | SLO และ alert | 10.7, 10.8 |
| `prometheus/tests/` | unit test ของ alert | 10.8 |
| `alertmanager/`, `runbooks/` | ส่งถึงใคร และให้ทำอะไร | 10.8 |
| `k8s/` | ชุดเดียวกันบน Kubernetes | 10.9 |
| `fault.sh` | [โจทย์พัง 10 แบบ](DRILLS.md) | 10.11 |

`app/faults.py` คือเฉลยของโจทย์ อย่าเพิ่งเปิด

## ตรวจ

```bash
./check.sh                # ตรวจไฟล์ ไม่ต้องเปิด lab
```

```bash
./test.sh signals         # ข้อมูลครบและเชื่อมกันได้
```

```bash
./test.sh faults 1 2 3    # โจทย์ที่ระบุเห็นอาการและหายหลัง reset
```

## ลบ

```bash
./down.sh                 # ลบข้อมูลที่เก็บไว้ด้วย
```

```bash
kind delete cluster --name obs
```
