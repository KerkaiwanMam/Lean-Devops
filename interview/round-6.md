# คำถามสัมภาษณ์ รอบ 6: GitOps, การปล่อยเวอร์ชัน และ EKS

ตอบออกเสียงก่อนเปิดดู ข้อละไม่เกิน 2 นาที ตัวเลขมาจาก lab ของ[บท 9](../lessons/09-gitops.md) บนเครื่องเดียว **ทำแบบฝึกแล้วแทนด้วยเลขของคุณ และบอกตรง ๆ ว่าเป็น lab** คำถามเรื่อง EKS และ ECS อยู่ข้อ 15 เป็นต้นไป

## พื้นฐาน

**1. GitOps คืออะไร ต่างจาก CI ที่สั่ง `kubectl apply` อย่างไร**

<details><summary>โครงคำตอบ</summary>

Git บอกสภาพที่ต้องการ ตัวที่อยู่ใน cluster เป็นฝ่ายดึงและเทียบตลอด ต่างกันสามอย่าง: CI ไม่ถือกุญแจ cluster, มีคนแก้ด้วยมือแล้วรู้และแก้กลับได้, การย้อนคือ `git revert`

**มักถามต่อ:** มีข้อเสียอะไร → มีระบบเพิ่มให้ดูแล, secret ต้องมีวิธีพิเศษ, CI ไม่รู้ทันทีว่า deploy สำเร็จ
</details>

**2. `Synced` กับ `Healthy` ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

`Synced` คือ cluster ตรงกับ Git `Healthy` คือของนั้นทำงาน ผมเคยใส่ image tag ที่ไม่มีจริง ได้ `Synced` แต่ Pod ใหม่เป็น `ErrImagePull`

**มักถามต่อ:** แล้วผู้ใช้ล่มไหม → ไม่ rolling update ไม่ปิดตัวเก่าจนกว่าตัวใหม่จะพร้อม
</details>

**3. `prune` กับ `selfHeal` คืออะไร ควรเปิดไหม**

<details><summary>โครงคำตอบ</summary>

ลบตาม Git / แก้กลับเมื่อมีคนแก้ด้วยมือ ค่าเริ่มต้นปิดทั้งคู่ ผมเปิดทั้งคู่ แล้วใส่ `Prune=false` กับของที่มีข้อมูล

**มักถามต่อ:** ถ้าเผลอลบไฟล์หมดล่ะ → Argo CD ไม่ยอมเมื่อเหลือศูนย์ แต่ถ้าเหลือบางส่วนจะลบตามปกติ จึงต้องกันรายชิ้นและมี CI
</details>

**4. push แล้วนานแค่ไหนกว่าจะขึ้น**

<details><summary>โครงคำตอบ</summary>

ค่าเริ่มต้นถาม Git ทุก 2–3 นาที ต่อ webhook แล้วผมวัดได้ 1.6 วินาที รอบถามยังอยู่เป็นตัวสำรอง
</details>

## ปล่อยและย้อน

**5. deploy แล้วพังใน prod ทำอย่างไร**

<details><summary>โครงคำตอบ</summary>

`git revert` ผ่านทางด่วนที่ตกลงไว้ ไม่ใช่ `kubectl rollout undo` เพราะ Git ยังสั่งตัวที่เสีย มันจะกลับมา ใน lab ใช้ 2.3 วินาทีเพราะ Pod เก่ายังอยู่ ย้อนก่อน หาสาเหตุทีหลัง

**มักถามต่อ:** ย้อนแล้วไม่หาย เพราะอะไรได้ → มี migration ที่เปลี่ยน schema, secret หรือสาเหตุไม่ใช่การ deploy
</details>

**6. เปลี่ยนชื่อ column โดยไม่หยุดระบบ ทำอย่างไร**

<details><summary>โครงคำตอบ</summary>

expand/contract ห้าขั้น: เพิ่มของใหม่ → เขียนทั้งสอง → คัดลอกแล้วอ่านของใหม่ → เลิกเขียนของเก่า → ลบ ผมลองทำทีเดียวแล้วพลาด 124 จาก 232 ครั้ง แบ่งห้าขั้นพลาด 0 จาก 1,071

**มักถามต่อ:** ทำไมรวมขั้นเขียนทั้งสองกับอ่านของใหม่ไม่ได้ → ระหว่าง rollout ตัวเก่ายังเขียนแค่ที่เดิม ตัวใหม่อ่านได้ค่าว่าง ไม่มี error
</details>

**7. ทำให้ migration รันก่อนแอปใน Argo CD อย่างไร**

<details><summary>โครงคำตอบ</summary>

Job เป็น hook: `PreSync` ถ้า database อยู่นอก หรือ `Sync` กับ wave ถ้าอยู่ในแอปเดียวกัน พังแล้วแอปใหม่ไม่ขึ้น ตัวเก่ายังทำงาน

**มักถามต่อ:** เจอปัญหาอะไร → Secret อยู่ wave หลัง Job จึงรอกันเอง ค้างที่ `waiting for completion of hook` แก้ด้วยการย้าย Secret ไป wave ก่อน
</details>

**8. blue-green กับ canary เลือกอย่างไร**

<details><summary>โครงคำตอบ</summary>

blue-green เปิดสองชุดแล้วสลับ ง่ายและย้อนเร็ว แต่ใช้ทรัพยากรสองเท่า canary ให้ส่วนน้อยลอง ต้องมี metric และ traffic พอ ผมให้ canary ดูอัตราสำเร็จ เวอร์ชันที่พัง 30% ถอยเองใน 27 วินาที ผู้ใช้เจอ 5%

**มักถามต่อ:** canary ผ่านแปลว่าไม่มีบั๊กไหม → ไม่ แปลว่าไม่แย่กว่าเกณฑ์ที่วัด
</details>

## ทีมและความปลอดภัย

**9. จัด repo อย่างไร branch ต่อ environment ดีไหม**

<details><summary>โครงคำตอบ</summary>

แยก repo โค้ดกับ config ใช้โฟลเดอร์ต่อ environment การเลื่อนขั้นคือเปลี่ยนเลขเวอร์ชันหนึ่งบรรทัด แบบ branch จะ merge ค่าที่ตั้งใจให้ต่างไปด้วย และค่อย ๆ ห่างกัน
</details>

**10. เก็บ secret อย่างไร**

<details><summary>โครงคำตอบ</summary>

ไม่เก็บค่าจริงใน Git มี secret manager แล้วใช้ External Secrets Operator ไม่มีก็ Sealed Secrets พร้อมสำรองกุญแจ ถ้าเคย commit ไปแล้วต้องเปลี่ยนรหัส

**มักถามต่อ:** เปลี่ยนใน Secrets Manager แล้วแอปเห็นเมื่อไร → Secret เปลี่ยนตามรอบ แต่ env ใน Pod ไม่เปลี่ยนจนกว่าจะ restart
</details>

**11. นักพัฒนา merge เข้า repo config ได้ เขายึด cluster ได้ไหม**

<details><summary>โครงคำตอบ</summary>

ได้ ถ้าใช้ project `default` เพราะ Argo CD มีสิทธิ์สูง ต้องจำกัดด้วย AppProject ผมลอง push ClusterRoleBinding แล้วถูกปฏิเสธ และปกป้องโฟลเดอร์ที่เก็บ AppProject ด้วย
</details>

## ไล่ปัญหาและกู้ระบบ

**12. push ตัวแก้แล้ว Argo CD ยังขึ้น error เดิม**

<details><summary>โครงคำตอบ</summary>

ดูเลข commit ในสถานะก่อน ถ้าเป็นตัวเก่าอาจกำลังลองใหม่กับ commit เดิมอยู่ `argocd app terminate-op` แล้วตั้ง `retry.refresh: true` กันไว้

**มักถามต่อ:** ถ้าขึ้น `Unknown` ทุกแอป → repo-server หรือ Git server
</details>

**13. cluster หายทั้งตัว กู้อย่างไร**

<details><summary>โครงคำตอบ</summary>

สร้าง cluster, ใส่กุญแจถอด secret, ติดตั้ง Argo CD, apply ไฟล์ root ใน lab ได้ครบใน 24 วินาที **แต่ database ว่าง** ข้อมูลต้องกู้จาก backup แยก

**มักถามต่อ:** วัดผลสำเร็จอย่างไร → จากมุมผู้ใช้ ไม่ใช่จากหน้าจอที่เขียว
</details>

**14. Argo CD ล่ม ผู้ใช้กระทบไหม**

<details><summary>โครงคำตอบ</summary>

ไม่ มันไม่อยู่ในเส้นทางของ request แค่ deploy ไม่ได้และไม่มีใครแก้ drift กลับมาแล้วอ่านสภาพล่าสุดจาก Git เอง ผมลองแล้วตามทันใน 3 วินาที
</details>

## EKS, ECS และ ECR

ตัวเลขราคาคำนวณด้วย [`cost.py`](../labs/eks/cost/cost.py) ผมยังไม่ได้รัน EKS จริง เมื่อทำ[ตอน 8.16](../lessons/k8s/16-eks-day.md) แล้วให้แทนด้วยผลของคุณ

**15. ECS หรือ EKS เลือกอย่างไร**

<details><summary>โครงคำตอบ</summary>

ถามก่อน: ทีมรู้ Kubernetes ไหม, แอปกี่ตัว, ต้องรันที่อื่นด้วยไหม แอปไม่กี่ตัวและไม่มีคนดูแล cluster ผมเลือก ECS บน Fargate คำนวณที่สิงคโปร์ แอปเล็ก 10 ตัวราว $175 ต่อเดือน เทียบกับ EKS $309 EKS คุ้มเมื่อใช้ของใน Kubernetes จริงหรือมีแอปเล็กหลายสิบตัว

**มักถามต่อ:** มีแอปเยอะแล้ว EKS ถูกกว่าเสมอไหม → ไม่ ถ้าจอง CPU เท่าเดิมราคาใกล้กัน จะถูกเมื่อจัดแอปเล็กลงเครื่องได้แน่น
</details>

**16. Auto Mode กับ node group ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

Auto Mode เลือกเครื่อง เปิด ปิด และเปลี่ยนเครื่องให้ รวมตัวจัดการ network, disk และ load balancer จ่ายเพิ่มราว 12% ของราคาเครื่อง node group เราเลือกและอัปเกรดเองทั้งหมด ผมเริ่มที่ Auto Mode แล้วเปลี่ยนเมื่อต้องเข้าเครื่องหรือใช้ AMI ของตัวเอง

**มักถามต่อ:** ใช้ Auto Mode แล้วไม่ต้องทำอะไรเลยใช่ไหม → ไม่ใช่ requests, probe, PDB และการอัปเกรดรุ่นยังเป็นของเรา
</details>

**17. Pod ต้องอ่าน S3 ให้สิทธิ์อย่างไร**

<details><summary>โครงคำตอบ</summary>

Pod Identity ผูก role กับ ServiceAccount หนึ่งตัวใน namespace หนึ่ง ได้สิทธิ์ชั่วคราว ไม่มี key ใน Secret ไม่ใส่ที่ role ของเครื่อง เพราะทุก Pod บนเครื่องจะได้ด้วย

**มักถามต่อ:** IRSA ได้ AccessDenied ดูอะไร → sub กับ aud ใน token เทียบกับ trust policy ที่เจอบ่อยคือ namespace ผิด หรือใช้ * กับ StringEquals
</details>

**18. เป็น admin ของบัญชี AWS แต่ kubectl บอกว่าไม่มีสิทธิ์**

<details><summary>โครงคำตอบ</summary>

IAM บอกว่าเป็นใคร ส่วน access entry บอกว่าทำอะไรใน cluster ได้ คนสร้าง cluster ได้ admin ให้เอง ถ้า CI เป็นคนสร้าง คนอื่นต้องถูกเพิ่มในโค้ด

**มักถามต่อ:** aws-auth คืออะไร → ConfigMap แบบเก่าที่ทำเรื่องเดียวกัน แก้ผิดแล้วทุกคนหลุด
</details>

**19. Ingress สร้างแล้วไม่มี ADDRESS**

<details><summary>โครงคำตอบ</summary>

Kubernetes แค่เก็บ object คนสร้าง load balancer คือ controller ผมดู class ตรงไหม, event ของ Ingress แล้วดูป้าย kubernetes.io/role/elb ของ subnet

**มักถามต่อ:** มี ADDRESS แล้วได้ 503 → health check path ไม่ตรงกับแอป
</details>

**20. ตั้งกฎ ECR ให้เก็บ 10 image ล่าสุด มีปัญหาอะไร**

<details><summary>โครงคำตอบ</summary>

image จาก pull request มาถี่กว่า จึงดัน image ที่ production ใช้ตกไป ECR ไม่รู้ว่าใครใช้อยู่ และอาการมาช้า จะพังวันที่เครื่องถูกเปลี่ยน ผมแยกกฎตามคำขึ้นต้นของ tag

**มักถามต่อ:** ตรวจก่อนใช้อย่างไร → start-lifecycle-policy-preview
</details>

**21. EKS cluster ที่ไม่อัปเกรดเกิดอะไร**

<details><summary>โครงคำตอบ</summary>

standard support 14 เดือน แล้วเข้า extended support อีก 12 เดือนซึ่งค่า cluster เป็น 6 เท่า เพิ่มราว $365 ต่อเดือน จากนั้น AWS อัปเกรดให้เองและย้อนไม่ได้

**มักถามต่อ:** อัปเกรดแล้วมีปัญหา → ย้อนได้หนึ่งรุ่นภายใน 7 วัน แต่เครื่องและแอปต้องจัดการเอง
</details>

**22. terraform destroy สำเร็จแล้ว ทำไมยังเสียเงิน**

<details><summary>โครงคำตอบ</summary>

Terraform ลบเฉพาะของที่ตัวเองสร้าง disk กับ load balancer ที่ Kubernetes สร้างอยู่นอก state ต้องลบ Ingress กับ PVC ก่อนลบ cluster แล้วถาม AWS ซ้ำว่าเหลืออะไร

**มักถามต่อ:** ป้องกันอย่างไร → ทำเป็น script ที่หยุดถ้ายังมี PV เหลือ
</details>

## เล่าโปรเจกต์

ตัวอย่างเมื่อสอบจบบทผ่านแล้ว: "ผมทำระบบที่ deploy ผ่าน pull request อย่างเดียว CI ไม่มีสิทธิ์ใน cluster เวอร์ชันที่มีบั๊กถอยเองจาก metric และเปลี่ยน schema ระหว่างมีคนใช้โดยพลาด 0 สิ่งที่ผมเรียนรู้มากที่สุดคือการย้อน code ง่าย แต่ database ไม่ย้อนตาม" แล้วเปิด repo ให้ดู
