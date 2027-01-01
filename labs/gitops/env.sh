# shellcheck shell=bash
# ใช้: source env.sh   ค่าที่ทุกคำสั่งของ lab ใช้ร่วมกัน (รหัสผ่านนี้ใช้ในเครื่องเท่านั้น)
export GITEA=http://localhost:3000 GIT_USER=dev GIT_PASSWORD=devops-lab-only
# ให้คำสั่ง argocd ต่อเข้า cluster เอง ไม่ต้องเปิด port-forward ค้างไว้
export ARGOCD_OPTS="--port-forward --port-forward-namespace argocd --plaintext"
