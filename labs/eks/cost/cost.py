#!/usr/bin/env python3
"""ประมาณค่าใช้จ่าย ECS Fargate เทียบ EKS Auto Mode (ตอน 8.12)

ใช้: ./cost.py day [ชั่วโมง]    lab ตอน 8.16 เปิดกี่ชั่วโมง เสียเท่าไร
     ./cost.py month            เปิดทั้งเดือน แอปกี่ตัวถึงคุ้ม
ไม่รวมค่าข้อมูลที่ส่ง log และภาษี ราคาอยู่ใน prices.json มีวันที่ตรวจกำกับ
"""
import json, math, pathlib, sys

P = json.loads(pathlib.Path(__file__).with_name("prices.json").read_text())
MONTH = 730  # ชั่วโมง
CPU, GB = 0.25, 0.5  # ขนาดเล็กสุดที่ Fargate มีให้
SMALL = (0.1, 0.25)  # แอปแบบ demo ใช้จริงประมาณนี้ Kubernetes จองเท่านี้ได้ Fargate จองไม่ได้
NODE, NODE_CPU, NODE_GB = "c6a.large", 2, 4
USABLE = 0.75  # ส่วนของเครื่องที่แอปใช้ได้จริง ที่เหลือเป็นของระบบและช่องว่าง


def ecs(apps):
    """ALB 1 ตัวมี public IP 2 ตัว และแต่ละ task มี public IP ของตัวเอง"""
    task = CPU * P["fargate_vcpu_hour"] + GB * P["fargate_gb_hour"] + P["public_ipv4_hour"]
    return {"task": apps * task, "load balancer": P["load_balancer_hour"] + 2 * P["public_ipv4_hour"]}


def eks(apps, size=(CPU, GB)):
    """อย่างน้อย 2 เครื่องเพื่อให้เครื่องหนึ่งล่มได้"""
    nodes = max(2, math.ceil(max(apps * size[0] / NODE_CPU, apps * size[1] / NODE_GB) / USABLE))
    return {
        "cluster": P["eks_cluster_hour"],
        f"เครื่อง {NODE} x{nodes}": nodes * P["node_hour"][NODE],
        "ค่าดูแลของ Auto Mode": nodes * P["auto_mode_fee_hour"][NODE],
        "load balancer": P["load_balancer_hour"] + 2 * P["public_ipv4_hour"],
        "NAT Gateway": P["nat_gateway_hour"] + P["public_ipv4_hour"],
        "disk": (nodes * 100 + 1) * P["gp3_gb_month"] / MONTH,  # ประมาณเครื่องละ 100 GB และของ Redis 1 GB
    }


def day(hours):
    for title, parts in (("ECS Fargate 2 task", ecs(2)), ("EKS Auto Mode 2 เครื่อง", eks(2))):
        print(f"{title} เปิด {hours:g} ชั่วโมง")
        for name, rate in parts.items():
            print(f"  ${rate * hours:>6.2f}  {name}")
        print(f"  ${sum(parts.values()) * hours:>6.2f}  รวม  (ลืมปิดทั้งเดือน ${sum(parts.values()) * MONTH:,.0f})\n")


def month():
    print("เปิดตลอดเดือน\n")
    print("  แอป  ECS Fargate  EKS จอง 0.25 vCPU  EKS จอง 0.1 vCPU")
    for apps in (2, 10, 20, 40, 80, 160):
        total = [sum(x.values()) * MONTH for x in (ecs(apps), eks(apps), eks(apps, SMALL))]
        print(f"{apps:>5}  {'$' + format(total[0], ',.0f'):>11}  {'$' + format(total[1], ',.0f'):>17}  {'$' + format(total[2], ',.0f'):>16}")
    extra = P["eks_extended_support_hour"] * MONTH
    print(f"\nปล่อยให้ Kubernetes หมด standard support: เพิ่มเดือนละ ${extra:,.0f} ต่อ cluster")


if __name__ == "__main__":
    print(f"ราคา {P['region']} ตรวจเมื่อ {P['checked']}  {P['currency']}\n")
    match sys.argv[1:]:
        case ["day"]: day(6)
        case ["day", hours]: day(float(hours))
        case ["month"]: month()
        case _: sys.exit(__doc__)
