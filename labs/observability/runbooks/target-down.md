# TargetDown / LinksMetricsMissing

**หมายความว่า:** Prometheus ดึง metric ไม่ได้ alert ที่คำนวณจาก metric ของ service นี้จะเงียบ เหลือแต่ `UsersFailing`

1. ผู้ใช้ยังใช้ได้ไหม `curl -i localhost:8080/recent` และดูเส้น "ผู้ใช้เจอ" บน dashboard
2. ใช้ไม่ได้ → แอปล่มจริง ไปที่ [error-budget.md](error-budget.md)
3. ใช้ได้ → ระบบเฝ้าเสียเอง ดูสาเหตุที่ <http://localhost:9090/targets> ช่อง Error
