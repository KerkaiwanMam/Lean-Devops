# 10.9 เฝ้าระบบบน Kubernetes

**จบตอนนี้ทำได้:** ติดตั้ง kube-prometheus-stack ให้มันดึง metric ของแอปเรา และรู้ว่าทำไมบางทีมันเงียบ

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [10.8](8-alerts.md), [8.9 Helm](../k8s/9-packaging.md)

บน Compose เราเขียนชื่อเป้าลงไฟล์ได้ บน Kubernetes Pod เกิดและตายตลอด IP เปลี่ยนทุกครั้ง ต้องให้ระบบหาเป้าเอง

## 1. ติดตั้ง

ใช้ cluster แยกชื่อ `obs` ต้องมี memory ว่างราว 4 GB ปิด lab Compose ก่อนถ้าเครื่องเล็ก

```bash
cd labs/observability/k8s
./up.sh
```

หัวใจคือคำสั่งเดียว

```bash
helm upgrade --install mon "$CHART" --namespace monitoring --create-namespace --values values.yaml
```

[kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack) รวมของเหล่านี้มาให้ รุ่น 97.3.1 บน cluster 3 เครื่องของเราได้

```console
NAME                                                    NODE
alertmanager-mon-kube-prometheus-stack-alertmanager-0   obs-worker2
mon-grafana-55686bbcb7-v7rgx                            obs-worker
mon-kube-prometheus-stack-operator-558cb5cf66-z96rd     obs-worker2
mon-kube-state-metrics-6d8cc8bb44-sjzfp                 obs-worker2
mon-prometheus-node-exporter-czks4                      obs-control-plane
mon-prometheus-node-exporter-gvshl                      obs-worker
mon-prometheus-node-exporter-w57qv                      obs-worker2
prometheus-mon-kube-prometheus-stack-prometheus-0       obs-worker
ServiceMonitor ที่แถมมา: 9
กฎ alert ที่แถมมา: 139
dashboard ที่แถมมา: 25
```

| ตัว | ให้อะไร |
|---|---|
| **Operator** | อ่าน `ServiceMonitor` กับ `PrometheusRule` แล้วเขียน config ให้ Prometheus |
| **node-exporter** | CPU, memory, disk ของเครื่อง หนึ่งตัวต่อ node (DaemonSet) |
| **kube-state-metrics** | สถานะของวัตถุ เช่น Deployment มี Pod พร้อมกี่ตัว |
| kubelet (มีอยู่แล้ว) | CPU, memory ของแต่ละ container |

ทั้งชุดใช้ memory ราว 660 MiB และ 11,000 เส้น ทั้งที่แอปเรายังเล็กนิดเดียว

## 2. ให้มันดึงจากแอปเรา

ไม่ต้องแก้ config ของ Prometheus สร้างวัตถุชื่อ **ServiceMonitor** ไว้ข้างแอป

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata: { name: shop, namespace: shop }
spec:
  selector:            # หา Service จาก label ของ Service
    matchExpressions: [{ key: app, operator: In, values: [links, checker] }]
  endpoints:
    - { port: http, path: /metrics, interval: 5s }    # ชื่อ port ไม่ใช่เลข
```

```mermaid
flowchart LR
  SM["ServiceMonitor<br/>app in (links, checker)"] -->|label| S["Service<br/>port ชื่อ http"] -->|selector| P1[Pod] & P2[Pod]
  O[Operator] -->|อ่าน| SM
  O -->|เขียน config| PR[Prometheus]
  PR -->|ดึงทุก Pod| P1 & P2
```

Prometheus ดึง**ทีละ Pod** ไม่ผ่าน Service จึงเห็นแยกตัว

```console
pod=links-5c4d97d7cc-6kcm4	2.05
pod=links-5c4d97d7cc-2kv9j	2.55
```

ทีมแอปดูแลไฟล์นี้เอง อยู่ใน repo config และ deploy ผ่าน GitOps ไปพร้อมแอปได้เลย

## 3. เมื่อมันเงียบ

ไม่มี metric และไม่มี error ที่ไหนเลย เป็นปัญหาที่เจอแทบทุกคน เราลองเปลี่ยนชื่อ port ใน ServiceMonitor จาก `http` เป็น `web`

```console
✓ ชื่อ port ผิด เป้าหายไปเงียบ ๆ (74 วินาที)
```

`kubectl describe servicemonitor` บอกว่า Prometheus รับไปแล้ว และ `Events: <none>` ไม่มีอะไรบอกว่าผิดเลย

ไล่ตามนี้

| ตรวจ | คำสั่ง |
|---|---|
| 1. แอปตอบ `/metrics` จริงไหม | `kubectl -n shop port-forward deploy/links 8080` แล้ว curl |
| 2. label ของ **Service** ตรงกับ selector ไหม | `kubectl -n shop get svc --show-labels` |
| 3. `port` เป็น**ชื่อ**ที่มีใน Service ไหม | `kubectl -n shop get svc links -o yaml` |
| 4. Prometheus เลือก ServiceMonitor นี้ไหม | `kubectl -n monitoring get prometheus -o yaml \| grep -A3 serviceMonitorSelector` |
| 5. NetworkPolicy กั้นไหม | ต้องยอมให้ namespace `monitoring` เข้ามา |

**ข้อ 4 คือตัวที่ทำให้เสียเวลามากที่สุด** ค่าเริ่มต้นของ chart เลือกเฉพาะวัตถุที่มี label `release: <ชื่อที่ติดตั้ง>`

```yaml
serviceMonitorSelector:
  matchLabels:
    release: "mon"
```

จะใส่ label ให้ครบ หรือปิดข้อจำกัดแบบที่ [`values.yaml`](../../labs/observability/k8s/values.yaml) ของเราทำก็ได้

```yaml
prometheusSpec:
  serviceMonitorSelectorNilUsesHelmValues: false
  ruleSelectorNilUsesHelmValues: false
```

## 4. Alert เป็นไฟล์เหมือนกัน

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata: { name: links, namespace: shop }
spec:
  groups:
    - name: links
      rules:
        - alert: LinksErrors
          expr: |
            sum by (namespace, service) (rate(http_requests_total{namespace="shop",service="links",code=~"5.."}[2m]))
              / sum by (namespace, service) (rate(http_requests_total{namespace="shop",service="links"}[2m])) > 0.05
          for: 30s
          labels: { severity: critical }
```

ทำให้ `checker` พัง แล้วจับเวลา

```bash
kubectl -n shop set env deployment/checker FAULT=f2
```

```console
✓ alert ถึงเวร (105 วินาที)
07:18:32 [page] FIRING   LinksErrors: ผู้ใช้ได้ error 5.338%
✓ แจ้งว่าหายแล้ว (300 วินาที)
```

**ข้อความว่าหายแล้วมาช้า 5 นาที** ทั้งที่แก้เสร็จเร็วกว่านั้นมาก เพราะ Alertmanager ส่งข้อความของกลุ่มเดิมซ้ำได้ทุก `group_interval` ซึ่งเริ่มต้นที่ 5 นาที อย่ารอข้อความนี้เพื่อยืนยันว่าแก้แล้ว ดูกราฟฝั่งผู้ใช้

## 5. คำถามที่ถามบ่อย

```promql
# ใช้ memory ใกล้เพดานแค่ไหน (ใกล้ 1 = จะถูกฆ่า)
sum by (pod)(container_memory_working_set_bytes{namespace="shop",container!=""})
  / sum by (pod)(kube_pod_container_resource_limits{namespace="shop",resource="memory"})

# Pod ที่เปิดใหม่ในชั่วโมงที่ผ่านมา
sum by (pod)(increase(kube_pod_container_status_restarts_total{namespace="shop"}[1h])) > 0

# ถูกบีบ CPU กี่เปอร์เซ็นต์ของเวลา
sum by (pod)(rate(container_cpu_cfs_throttled_periods_total{namespace="shop"}[5m]))
  / sum by (pod)(rate(container_cpu_cfs_periods_total{namespace="shop"}[5m]))

# Deployment ที่ Pod พร้อมไม่ครบ
kube_deployment_status_replicas_available < kube_deployment_spec_replicas
```

ข้อแรกใน lab ได้ `links` 0.26, `redis` 0.05 ข้อสามจะว่างถ้าไม่มีใครตั้ง CPU limit

**`container!=""` จำเป็น** ไม่ใส่แล้วนับซ้ำ เพราะมีเส้นที่เป็นยอดรวมของทั้ง Pod อยู่ด้วย

## 6. อะไรที่แถมมาแล้วต้องปรับ

**กฎ 139 ข้อไม่ได้เหมาะกับทุก cluster** ใน kind และ EKS เราดึง metric ของ etcd กับ scheduler แบบปกติไม่ได้ กฎของมันจึงดังลวงตั้งแต่วันแรก `values.yaml` ของเราปิดสี่ตัวนี้

```yaml
kubeControllerManager: { enabled: false }
kubeScheduler: { enabled: false }
kubeEtcd: { enabled: false }
kubeProxy: { enabled: false }
```

หลังปิด เหลือ `Watchdog` ดังตัวเดียว ซึ่งถูกแล้ว **ต้องได้สภาพนี้ก่อนต่อเข้าโทรศัพท์ใคร**

**Log กับ trace ไม่ได้มากับชุดนี้** ติดตั้ง Loki, Tempo และ Collector เพิ่ม โดยให้ Collector รันบนทุก node เพื่ออ่าน log ของทุก Pod ส่วนนี้เราทดสอบบน Compose เท่านั้น

**ใช้บน EKS** หลักการเดียวกัน หรือใช้ Amazon Managed Prometheus กับ Managed Grafana แทนการดูแลเอง เรายังไม่ได้ลอง

## แบบฝึก

1. ทำหัวข้อ 3 เอง เปลี่ยนชื่อ port ให้ผิด จับเวลาว่าใช้กี่นาทีหาเจอตามตาราง แล้วแก้ด้วย `kubectl apply -f monitor.yaml`
2. ตั้ง memory limit ของ `checker` เป็น `40Mi` แล้วดู `kube_pod_container_status_restarts_total` และ `kube_pod_container_status_last_terminated_reason`
3. เขียน PrometheusRule "Deployment ใน `shop` มี Pod พร้อมไม่ครบนาน 5 นาที" ควรเป็น critical ไหม
4. นำไฟล์ `monitor.yaml` เข้า repo config ของ[บท 9](../09-gitops.md) AppProject ต้องอนุญาตอะไรเพิ่ม

<details><summary>แนวตอบ</summary>

1. ถ้าเริ่มจากหน้า Targets แล้วไม่เห็นชื่อเลย แปลว่าปัญหาอยู่ที่ข้อ 2–4
2. แอปใช้ราว 67 MiB จึงถูกฆ่าตั้งแต่เปิด เห็น `reason="OOMKilled"`
3. ส่วนใหญ่เป็น ticket เพราะ Pod ที่เหลือยังให้บริการได้ ผู้ใช้เดือดร้อนเมื่อไร alert ที่อาการจะดังเอง
4. ชนิด `ServiceMonitor` และ `PrometheusRule` ใน group `monitoring.coreos.com` ถ้ามี `namespaceResourceWhitelist`
</details>

## เช็กความเข้าใจ

1. kube-state-metrics กับ node-exporter ต่างกันอย่างไร
2. ServiceMonitor ถูกทุกอย่างแต่ไม่มีเป้าใน Prometheus ดูอะไรต่อ
3. ทำไม Prometheus ดึงจาก Pod โดยตรง ไม่ผ่าน Service

<details><summary>เฉลย</summary>

1. ตัวแรกบอกสถานะวัตถุใน Kubernetes ตัวหลังบอกทรัพยากรของเครื่อง
2. `serviceMonitorSelector` และ `serviceMonitorNamespaceSelector` ของวัตถุ Prometheus
3. ผ่าน Service จะได้ Pod สุ่มหนึ่งตัวต่อครั้ง counter จะกระโดดไปมา และไม่รู้ว่าตัวไหนพัง
</details>

## อ่านต่อ

- [Prometheus Operator: Getting started](https://prometheus-operator.dev/docs/developer/getting-started/) · [Troubleshooting](https://prometheus-operator.dev/docs/platform/troubleshooting/)
- [kube-state-metrics](https://github.com/kubernetes/kube-state-metrics)

[← 10.8](8-alerts.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.10 ดูแลระบบเฝ้า →](10-operate.md)
