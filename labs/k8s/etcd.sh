#!/usr/bin/env bash
# สำรองและกู้ etcd ของ cluster ฝึก (ตอน 8.11)  ใช้: ./etcd.sh backup | restore
# restore จะย้อนทุก object ใน cluster กลับไปตอนที่สำรอง ใช้กับ kind เท่านั้น
set -euo pipefail

node=lab-control-plane
pki=/etc/kubernetes/pki/etcd
etcd() { kubectl --namespace kube-system exec "etcd-$node" -- "$@"; }

case "${1:-}" in
  backup)
    etcd etcdctl --cacert=$pki/ca.crt --cert=$pki/server.crt --key=$pki/server.key \
      snapshot save /var/lib/etcd/snap.db
    etcd etcdutl snapshot status /var/lib/etcd/snap.db --write-out table
    ;;
  restore)
    # 1. แตก snapshot เป็นโฟลเดอร์ใหม่ เลข revision ต้องกระโดดไปข้างหน้า
    #    ไม่อย่างนั้น controller ที่จำเลขเก่าไว้จะไม่เห็นการเปลี่ยนแปลง
    docker exec $node rm -rf /var/lib/etcd/restored
    ip=$(kubectl get node $node -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
    etcd etcdutl snapshot restore /var/lib/etcd/snap.db --data-dir /var/lib/etcd/restored \
      --name $node --initial-cluster "$node=https://$ip:2380" \
      --initial-advertise-peer-urls "https://$ip:2380" \
      --bump-revision 1000000000 --mark-compacted
    # 2. หยุด control plane สลับโฟลเดอร์ แล้วเปิดใหม่
    docker exec $node bash -c '
      set -e
      mkdir -p /root/stopped
      mv /etc/kubernetes/manifests/*.yaml /root/stopped/
      for i in $(seq 60); do
        [ -z "$(crictl ps --quiet --name "etcd|kube-apiserver")" ] && break; sleep 1
      done
      mv /var/lib/etcd/member "/var/lib/etcd/member.old-$(date +%s)"
      mv /var/lib/etcd/restored/member /var/lib/etcd/member
      mv /root/stopped/*.yaml /etc/kubernetes/manifests/'
    until kubectl get --raw /readyz > /dev/null 2>&1; do sleep 1; done
    kubectl get nodes
    ;;
  *)
    sed -n '2,3p' "$0"
    exit 2
    ;;
esac
