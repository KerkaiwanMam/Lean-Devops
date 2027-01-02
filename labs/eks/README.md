# Lab EKS, ECR และ ECS

ย้ายแอป `demo` จาก [lab Kubernetes](../k8s/README.md) ขึ้น AWS ใช้กับตอน [8.12](../../lessons/k8s/12-aws-choices.md)–[8.16](../../lessons/k8s/16-eks-day.md)

**ทุกอย่างทำในเครื่องได้โดยไม่เสียเงิน ยกเว้น `up.sh`** ซึ่งสร้าง EKS จริง ราวชั่วโมงละ $0.42 และถามยืนยันก่อนเสมอ

**ต้องมี:** ทุกอย่างของ lab Kubernetes, Terraform 1.11 ขึ้นไป และ Python 3.11 ขึ้นไป

| ไฟล์ | ทำอะไร | ตอน | แตะ AWS |
|---|---|---|---|
| `cost/cost.py` | เทียบค่าใช้จ่าย ECS กับ EKS | 8.12 | ไม่ |
| `ecs/` | แอปบน ECS Fargate ทั้งชุดในไฟล์เดียว | 8.12 | เมื่อ apply |
| `registry/lifecycle.py` | ลองกฎลบ image ก่อนใช้จริง | 8.13 | ไม่ |
| `infra/` | EKS Auto Mode, ECR, สิทธิ์ และ network | 8.14 | เมื่อ apply |
| `nodegroup/` | สิ่งที่ต้องทำเองเมื่อไม่ใช้ Auto Mode | 8.14 | เมื่อ apply |
| `identity/token.sh` | ดู token ของ Pod และลองสวม role บน kind | 8.15 | ไม่ |
| `platform/`, `shop/` | manifest ของ cluster และของแอป | 8.15 | ไม่ |
| `up.sh`, `down.sh` | เปิดและลบของจริง | 8.16 | **ใช่ เสียเงิน** |
| `leftovers.sh` | หาของที่ยังเสียเงินอยู่ อ่านอย่างเดียว | 8.16 | อ่าน |
| `drills/` | ไฟล์ที่ผิดให้หาและแก้ | 8.13, 8.15 | ไม่ |

## ทดสอบ

```bash
./test.sh static      # ไฟล์ Kubernetes และรูปแบบ
./test.sh terraform   # terraform test ใช้ provider จำลอง
./test.sh tools       # กฎลบ image และค่าใช้จ่าย
./test.sh aws         # สร้างและลบกับ AWS จำลอง ราว 3 นาที ต้องมี moto
./test.sh kind        # ต้อง ../k8s/up.sh ก่อน และใช้ cluster ที่ยังไม่มี namespace shop
```

[`eks-lab.yml`](../../.github/workflows/eks-lab.yml) รันครบทั้งห้าชุดทุกครั้งที่แก้ **ไม่มีชุดไหนพิสูจน์ EKS จริง** AWS จำลองตรวจได้ว่าคำสั่งถูกรูปแบบและลบได้ครบเท่านั้น
