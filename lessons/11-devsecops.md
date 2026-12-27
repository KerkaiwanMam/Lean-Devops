# บทที่ 11: DevSecOps

**เป้าหมาย:** ตอบได้ว่า "สิ่งที่รันอยู่ใน production มาจากโค้ดของเราจริงหรือไม่" พร้อมหลักฐาน

บทก่อน ๆ ทำไปแล้วหลายเรื่อง ทั้ง container ที่ไม่ใช่ root, OIDC, IAM แบบสิทธิ์น้อยสุด, RBAC บทนี้ปิดช่องที่เหลือ คือ **supply chain**

## 11.1 กรณีศึกษา: เครื่องมือความปลอดภัยถูกเจาะเสียเอง

เมื่อ 19 มีนาคม 2026 ผู้โจมตีที่ได้ credential ของโครงการ **Trivy** ซึ่งเป็นเครื่องมือสแกนช่องโหว่ยอดนิยม ย้าย version tag 76 จาก 77 ตัวของ `trivy-action` ไปชี้โค้ดขโมย credential และปล่อย Trivy v0.69.4 ปลอม ([advisory](https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23))

pipeline ที่อ้างด้วย tag รันโค้ดอันตรายได้ **โดยที่ไฟล์ workflow ไม่เปลี่ยนเลย** บทเรียน:

- pin ด้วย commit SHA เต็ม
- job ที่สแกนไม่ควรถือสิทธิ์ deploy หรือ secret
- credential อายุสั้นจำกัดความเสียหายได้

Trivy ยังเป็นเครื่องมือที่ใช้เรียนได้ แต่อ่าน advisory เพื่อเลี่ยงเวอร์ชันที่ได้รับผลกระทบ แล้ว pin เวอร์ชันที่ปลอดภัย

## 11.2 OWASP Top 10 CI/CD Security Risks

รายการจาก [OWASP](https://owasp.org/www-project-top-10-ci-cd-security-risks/) คอลัมน์ขวาคือจุดที่แผนนี้รับมือ

| รหัส | ความเสี่ยง | รับมืออย่างไร |
|---|---|---|
| CICD-SEC-1 | Insufficient Flow Control Mechanisms | branch protection, บังคับ review |
| CICD-SEC-2 | Inadequate Identity and Access Management | MFA, ถอดสิทธิ์คนที่ออก |
| CICD-SEC-3 | Dependency Chain Abuse | lock file, ตรวจ dependency |
| CICD-SEC-4 | Poisoned Pipeline Execution | ไม่ให้โค้ดจาก fork เข้าถึง secret |
| CICD-SEC-5 | Insufficient PBAC | แยกสิทธิ์ตาม job |
| CICD-SEC-6 | Insufficient Credential Hygiene | OIDC, สแกน secret |
| CICD-SEC-7 | Insecure System Configuration | อัปเดต runner, ปิดค่าที่ไม่ใช้ |
| CICD-SEC-8 | Ungoverned Usage of 3rd Party Services | อนุญาตเฉพาะ action ที่ตรวจแล้ว |
| CICD-SEC-9 | Improper Artifact Integrity Validation | เซ็นและตรวจลายเซ็น |
| CICD-SEC-10 | Insufficient Logging and Visibility | เก็บ log ว่าใคร deploy อะไร เมื่อไร |

## 11.3 การตรวจในแต่ละขั้น

| ขั้น | ตรวจอะไร | ตัวอย่างเครื่องมือ |
|---|---|---|
| ก่อน commit | secret | gitleaks |
| Pull request | ช่องโหว่ในโค้ด (SAST), dependency (SCA), IaC | CodeQL, Dependabot, Trivy หรือ Checkov |
| หลัง build | ช่องโหว่ใน image และสร้าง SBOM | Trivy หรือ Grype, Syft |
| ก่อนรัน | ลายเซ็นและนโยบาย | cosign, Kyverno |

**อย่าให้ทุก finding บล็อก merge** เริ่มจากบล็อกเฉพาะระดับ critical ที่มีเวอร์ชันแก้แล้ว ที่เหลือให้เข้าคิวพร้อมกำหนดเสร็จ ถ้าแจ้งเตือนมากเกินไป ทีมจะเลิกอ่าน

## 11.4 SBOM, ลายเซ็น และ provenance

- **SBOM** รายการส่วนประกอบทั้งหมด เมื่อมีช่องโหว่ใหม่ จะรู้ทันทีว่าระบบไหนโดน
- **ลายเซ็น** ยืนยันว่าใครเป็นคนสร้าง cosign แบบ keyless ใช้ตัวตนจาก OIDC จึงไม่มี key ให้ดูแล ตอนตรวจ **ต้องระบุตัวตนที่คาดไว้** ถ้าใช้ pattern ที่รับทุกคน ก็เท่ากับไม่ได้ตรวจ ([Sigstore](https://docs.sigstore.dev/cosign/verifying/verify/))
- **Provenance** หลักฐานว่าสร้างจากโค้ดไหน ด้วย workflow ไหน

[SLSA](https://slsa.dev/spec/v1.2/build-track-basics) แบ่งระดับของการ build:

| ระดับ | ข้อกำหนด |
|---|---|
| L1 | มี provenance แต่ปลอมได้ง่าย |
| L2 | build บน platform กลางที่สร้างและเซ็น provenance เอง |
| L3 | platform แยกแต่ละ build ออกจากกัน และขั้นตอน build เข้าไม่ถึง key ที่ใช้เซ็น |

GitHub artifact attestations ให้ระดับ L2 และไปถึง L3 ได้เมื่อใช้ร่วมกับ reusable workflow ใช้ได้กับ repo สาธารณะทุกแผน ส่วน repo ส่วนตัวต้องใช้ Enterprise Cloud ([GitHub](https://docs.github.com/en/actions/concepts/security/artifact-attestations)) การมี attestation **ไม่ได้แปลว่า image ไม่มีช่องโหว่** แค่บอกว่ามาจากไหน

## Lab

1. เพิ่มการสแกน secret, dependency และ image ใน pipeline โดยให้ job สแกนมีแค่ `contents: read`
2. สร้าง SBOM และ attestation ให้ image แล้วตรวจด้วย `gh attestation verify`
3. ตั้ง Kyverno ให้รับเฉพาะ image ที่เซ็นโดย workflow ของเรา
4. **ทำให้พัง:** deploy image ที่ไม่ได้เซ็น ต้องถูกปฏิเสธ และ commit key ปลอมใน branch ทดลอง ต้องถูกจับได้
5. ไล่ตาราง OWASP ทีละข้อ จดว่าระบบของเรายังขาดอะไร

## เช็กความเข้าใจ

1. ในกรณี Trivy ใครที่ pin ด้วย SHA ของเวอร์ชันก่อนหน้าจะรอด เพราะอะไร
2. SBOM กับ provenance ตอบคำถามต่างกันอย่างไร
3. ตรวจลายเซ็นผ่านแล้ว แปลว่า image ปลอดภัยไหม

<details><summary>เฉลย</summary>

1. SHA ชี้ไปยังเนื้อหาเดิมเสมอ การย้าย tag จึงไม่มีผล
2. SBOM บอกว่ามีอะไรอยู่ข้างใน provenance บอกว่าถูกสร้างจากอะไรและอย่างไร
3. ไม่ แค่ยืนยันที่มาและว่าไม่ถูกแก้ ยังต้องสแกนช่องโหว่
</details>

## แหล่งเรียน

- [OWASP CI/CD Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/CI_CD_Security_Cheat_Sheet.html)
- [NIST SP 800-204D](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-204D.pdf): แนวทางใส่ supply chain security ใน CI/CD
- [Kubernetes Security Checklist](https://kubernetes.io/docs/concepts/security/security-checklist/)

[← ก่อนหน้า](10-observability-sre.md) · [Capstone →](../README.md#capstone)
