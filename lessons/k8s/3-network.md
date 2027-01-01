# 8.3 Service, DNS และ Gateway

**จบตอนนี้ทำได้:** ให้แอปเรียกหากันด้วยชื่อ เปิดให้คนนอกเข้าผ่าน Gateway แบ่ง traffic ให้เวอร์ชันใหม่ 10% และรู้ว่าเรียกไม่ได้เพราะติดตรงไหน

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.2](2-workloads.md), [บท 2 Networking](../02-networking.md)

## 1. Pod เปลี่ยน IP ตลอด แล้วจะเรียกหากันอย่างไร

Pod มี IP ของตัวเอง และทุก Pod คุยกันได้ข้ามเครื่อง แต่ทุกครั้งที่ deploy ชื่อและ IP เปลี่ยนหมด **Service** แก้เรื่องนี้ด้วยการให้ชื่อและ IP ที่ไม่เปลี่ยน แล้วส่งต่อไปยัง Pod ที่พร้อมอยู่ตอนนั้น เหมือนเบอร์กลางของบริษัทที่โอนสายให้พนักงานที่ว่าง

```yaml
apiVersion: v1
kind: Service
metadata:
  name: demo
spec:
  selector: { app: demo }   # ส่งให้ Pod ที่มี label นี้
  ports:
    - name: http
      port: 80              # เลขที่คนอื่นเรียก
      targetPort: http      # เลข (หรือชื่อ) port ใน container
```

```console
$ kubectl describe service demo
Selector:                 app=demo
Type:                     ClusterIP
IP:                       10.96.72.224
Port:                     http  80/TCP
TargetPort:               http/TCP
Endpoints:                10.244.2.19:8080,10.244.1.15:8080,10.244.1.16:8080
```

**Endpoints คือบรรทัดที่สำคัญที่สุด** มันคือ Pod ที่ Service จะส่งงานให้จริง ว่างเมื่อไรคือเรียกไม่ได้เมื่อนั้น

ใช้ชื่อ port (`http`) แทนเลขใน `targetPort` ถ้าแอปเปลี่ยน port แก้ที่ container ที่เดียวพอ

## 2. เรียกด้วยชื่อ

```console
$ kubectl run t --image=busybox:1.37 --restart=Never --rm -it -- sh
/ # wget -qO- demo/version
{"version":"2"}
/ # cat /etc/resolv.conf
search shop.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

DNS ใน cluster (CoreDNS) ต่อท้ายชื่อให้เองตามบรรทัด `search` ชื่อเต็มคือ `demo.shop.svc.cluster.local` หรือ *ชื่อ Service.namespace*.svc.cluster.local

ลองเรียกจาก namespace อื่น

```console
/ # wget -qO- demo/version
wget: bad address 'demo'
/ # wget -qO- demo.shop/version
{"version":"2"}
```

ชื่อสั้นหาเฉพาะใน namespace เดียวกัน ข้ามห้องต้องใส่ชื่อห้อง และสังเกตว่าเรียกข้าม namespace **ได้ตามปกติ** namespace แยกชื่อ ไม่ได้กั้น network (วิธีกั้นอยู่ในตอน 8.8)

## 3. ข้างในทำงานอย่างไร

`10.96.72.224` ไม่มีเครื่องไหนเป็นเจ้าของ **kube-proxy** บนทุก node เขียนกฎไว้ว่าใครส่งไปที่ IP นี้ ให้เปลี่ยนปลายทางเป็น Pod

```console
$ docker exec lab-worker iptables-save -t nat | grep shop/demo
... -d 10.96.72.224/32 ... --dport 80 -j KUBE-SVC-QEPMZLY2FWI4VRBB
... "shop/demo:http -> 10.244.1.15:8080" --mode random --probability 0.33333333349 ...
... "shop/demo:http -> 10.244.1.16:8080" --mode random --probability 0.50000000000 ...
```

มี 3 Pod ตัวแรกได้โอกาส 1 ใน 3 ถ้าไม่โดนตัวที่สองได้ 1 ใน 2 ที่เหลือเป็นของตัวที่สาม รวมแล้วเท่ากัน

จากภาพนี้อธิบายได้สองเรื่องที่คนสงสัย

- **เลือก Pod ตอนเปิด connection ไม่ใช่ทุก request** แอปที่เปิด connection ค้างไว้ (เช่น gRPC หรือ HTTP keep-alive) จะคุยกับ Pod เดิมตลอด เพิ่ม Pod แล้วโหลดจึงไม่กระจาย
- **`ping` Service ไม่ได้** ไม่ใช่เรื่องผิดปกติ กฎมีเฉพาะ port ที่ประกาศ

## 4. ชนิดของ Service

| ชนิด | เข้าจากไหน | ใช้เมื่อ |
|---|---|---|
| `ClusterIP` (ค่าเริ่มต้น) | ใน cluster เท่านั้น | เกือบทุกอย่าง |
| `NodePort` | IP ของ node ทุกตัว port 30000–32767 | ทดลอง หรือมี load balancer ของตัวเองข้างหน้า |
| `LoadBalancer` | IP ภายนอก | บน cloud ผู้ให้บริการสร้าง load balancer ให้ **คิดเงินต่อตัว** |
| headless (`clusterIP: None`) | ใน cluster | อยากได้ IP ของทุก Pod ไม่ใช่ตัวกลาง ใช้กับ database |

ใน kind ไม่มีใครสร้าง load balancer ให้ จึงค้างแบบนี้ตลอดไป

```console
NAME      TYPE           CLUSTER-IP      EXTERNAL-IP   PORT(S)
demo-lb   LoadBalancer   10.96.152.154   <pending>     80:30152/TCP
```

headless ตอบ IP ของทุกตัว ไม่ใช่ IP เดียว

```console
$ nslookup demo-h.shop.svc.cluster.local
Address: 10.244.1.16
Address: 10.244.2.19
Address: 10.244.1.15
```

## 5. Gateway: ประตูสำหรับคนนอก

ให้ทุกแอปมี `LoadBalancer` ของตัวเองทั้งแพงและจัดการใบรับรองยาก จึงใช้ประตูเดียวแล้วแยกทางตามชื่อเว็บและ path

คุณจะเจอสองแบบ

- **Ingress** ของเดิม พบในระบบส่วนใหญ่ที่มีอยู่ โครงการ Kubernetes หยุดพัฒนาแล้วและ[แนะนำให้ใช้ Gateway แทน](https://kubernetes.io/docs/concepts/services-networking/ingress/) แต่ไม่มีแผนถอดออก ตัว controller ยอดนิยมอย่าง ingress-nginx [หยุดดูแลตั้งแต่มีนาคม 2026](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)
- **Gateway API** ของใหม่ แบ่งหน้าที่ชัด **เรียนอันนี้เป็นหลัก แต่อ่าน Ingress ให้ออก**

| Object | ใครดูแล | เปรียบเทียบ |
|---|---|---|
| `GatewayClass` | ผู้ให้บริการ | ยี่ห้อของประตู |
| `Gateway` | ทีม platform | ประตูบานนี้ เปิดช่องไหน ใบรับรองอะไร |
| `HTTPRoute` | ทีมแอป | ป้ายบอกทางหลังประตู |

ทีมแอปแก้ป้ายของตัวเองได้โดยไม่แตะประตู เป็นเหตุผลหลักที่เปลี่ยนจาก Ingress ซึ่งรวมทุกอย่างไว้ object เดียว

### ติดตั้งและใช้

Gateway API เป็นแค่ข้อตกลง ต้องมีโปรแกรมทำตาม เราใช้ Envoy Gateway

```bash
./addons.sh gateway
kubectl apply -f examples/gateway.yaml
```

ส่วนสำคัญของ [`gateway.yaml`](../../labs/k8s/examples/gateway.yaml)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: demo
spec:
  parentRefs: [{ name: web }]          # ติดป้ายที่ประตูไหน
  hostnames: [demo.example.com]
  rules:
    - backendRefs:
        - { name: demo, port: 80 }     # ส่งไป Service ไหน
```

```console
$ kubectl get gateway,httproute
NAME                                    CLASS   ADDRESS        PROGRAMMED   AGE
gateway.gateway.networking.k8s.io/web   envoy   10.96.104.68   True         12s

NAME                                       HOSTNAMES              AGE
httproute.gateway.networking.k8s.io/demo   ["demo.example.com"]   12s
```

`PROGRAMMED True` แปลว่าประตูพร้อม ใน kind ต้องเจาะอุโมงค์เข้าไป

```bash
service=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=web -o name)
kubectl -n envoy-gateway-system port-forward "$service" 8888:80
```

```console
$ curl -H 'Host: demo.example.com' localhost:8888/version
{"version":"1"}
$ curl -o /dev/null -w '%{http_code}\n' localhost:8888/version
404
```

ครั้งที่สองไม่ได้บอกชื่อเว็บ จึงไม่มีป้ายไหนตรง **404 จากประตูกับ 404 จากแอปคนละเรื่องกัน** ดู header `server:` ว่าใครตอบ

## 6. Canary: ให้ 10% ลองก่อน

Rolling update เปลี่ยนทุกคนภายในไม่กี่นาที **canary** ส่งคนส่วนน้อยไปก่อน เจอปัญหาก็กระทบน้อย ตั้งน้ำหนักได้ที่ป้าย

```yaml
  rules:
    - backendRefs:
        - { name: demo, port: 80, weight: 90 }
        - { name: demo-canary, port: 80, weight: 10 }
```

`kubectl apply -f examples/canary.yaml` แล้วเรียก 200 ครั้ง

```console
    180 {"version":"1"}
     20 {"version":"2"}
```

ได้ 10% พอดี และไม่ขึ้นกับจำนวน Pod ค่อย ๆ ปรับ 10 → 50 → 100 ระหว่างดู error ถ้าไม่ดีตั้งเป็น 0 มีผลทันที บท 9 ให้เครื่องมือปรับแทนคน

## 7. เรียกไม่ได้ ไล่จากไหน

ไล่จากในออกนอก แต่ละขั้นตัดสาเหตุได้ครึ่งหนึ่ง

```mermaid
flowchart TD
  A[เรียกแอปไม่ได้] --> B{Pod READY ไหม}
  B -- ไม่ --> B1[ดูตอน 8.4 และ 8.10]
  B -- ใช่ --> C{describe service<br/>มี Endpoints ไหม}
  C -- ว่าง --> C1[selector ไม่ตรงกับ label]
  C -- มี --> D{เรียก Service จากใน cluster ได้ไหม}
  D -- refused --> D1[targetPort ไม่ตรงกับที่แอปฟัง]
  D -- timeout --> D2[NetworkPolicy]
  D -- ได้ --> E[ปัญหาอยู่ที่ Gateway<br/>ดู HTTPRoute, hostname]
```

### Endpoints ว่าง

```console
$ kubectl get endpointslices -l kubernetes.io/service-name=demo
NAME         ADDRESSTYPE   PORTS     ENDPOINTS   AGE
demo-hrgls   IPv4          <unset>   <unset>     3m28s
$ wget -qO- demo/version
wget: can't connect to remote host (10.96.72.224): Connection refused
```

selector ไม่ตรงกับ label **ไม่มีที่ไหนแจ้ง error** เพราะ Service ที่ยังไม่มี Pod เป็นเรื่องปกติในสายตา Kubernetes

> **กับดัก:** `kubectl get endpointslices` แสดง IP ของ Pod ที่ *ยังไม่พร้อม* ด้วย เราเจอ Pod ที่ readiness ไม่ผ่าน คำสั่งนี้แสดง IP ปกติ แต่เรียกแล้วถูกปฏิเสธ
>
> ```console
> $ kubectl get endpointslices
> demo-jx4vm   IPv4   8080   10.244.1.64
> $ kubectl describe service demo | grep Endpoints
> Endpoints:
> ```
>
> ใช้ `describe service` ตัดสิน มันนับเฉพาะตัวที่พร้อม

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกผลลัพธ์รันจริงบน kind กับ Envoy Gateway v1.10.1 ยังไม่ได้ลอง: load balancer ของ cloud, HTTPS ที่ Gateway และ Ingress

## แบบฝึก

1. เรียก `demo` จาก Pod ใน namespace อื่น ทั้งชื่อสั้นและชื่อเต็ม
2. เพิ่มป้ายให้ path `/metrics` ตอบ 404 จากประตู โดยแอปไม่ต้องรู้
3. ปรับ canary เป็น 50/50 แล้วเป็น 0/100 ระหว่างมี traffic
4. อ่าน [ตัวอย่าง Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/#the-ingress-resource) แล้วแปลงเป็น HTTPRoute
5. **ทำให้พัง:** เปลี่ยน `targetPort` เป็น 80 ดูว่า Endpoints ว่างไหม และ error ต่างจาก selector ผิดอย่างไร
6. **โจทย์ซ่อม:** เพิ่ม Pod จาก 3 เป็น 10 แต่ Pod ใหม่ไม่มีงานเข้าเลย แอปข้างหน้าเปิด connection ค้างไว้

<details><summary>แนวตอบข้อ 5 และ 6</summary>

ข้อ 5: Endpoints มีครบแต่เป็น port 80 ซึ่งไม่มีใครฟัง ได้ `Connection refused` เหมือนกัน ต่างที่ต้องดูเลข port ใน Endpoints

ข้อ 6: Service เลือก Pod ตอนเปิด connection เท่านั้น ให้ฝั่งเรียกปิดเปิด connection เป็นระยะ หรือใช้ proxy ที่กระจายทีละ request
</details>

## เช็กความเข้าใจ

1. ทำไมไม่ใช้ IP ของ Pod ตรง ๆ
2. `port` กับ `targetPort` ต่างกันอย่างไร
3. namespace ต่างกันเรียกหากันได้ไหม
4. `kubectl get endpointslices` มี IP แต่เรียกไม่ได้ เป็นเพราะอะไรได้บ้าง

<details><summary>เฉลย</summary>

1. เปลี่ยนทุกครั้งที่ Pod ถูกแทนที่
2. เลขที่คนเรียกใช้ กับเลขที่แอปฟังจริงใน container
3. ได้ ต้องใส่ชื่อ namespace และจะกั้นต้องใช้ NetworkPolicy
4. Pod ยังไม่พร้อม, port ไม่ตรงกับที่แอปฟัง หรือ NetworkPolicy กั้น
</details>

## อ่านต่อ

- [Service](https://kubernetes.io/docs/concepts/services-networking/service/) · [DNS](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/)

[← 8.2](2-workloads.md) · [ถัดไป: 8.4 อัปเดตโดยผู้ใช้ไม่รู้สึก →](4-release.md)
