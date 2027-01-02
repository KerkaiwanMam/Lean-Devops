variable "allowed_cidrs" {
  description = "IP ที่เรียก API server ได้ เช่น [\"203.0.113.7/32\"] ดู IP ตัวเองที่ https://checkip.amazonaws.com"
  type        = list(string)

  validation {
    condition     = length(var.allowed_cidrs) > 0 && alltrue([for cidr in var.allowed_cidrs : can(cidrhost(cidr, 0)) && tonumber(split("/", cidr)[1]) >= 24])
    error_message = "ใส่เป็นช่วง IP ที่แคบกว่าหรือเท่ากับ /24 ห้ามเปิดให้ทั้งอินเทอร์เน็ต"
  }
}

variable "kubernetes_version" {
  description = "เวอร์ชันของ Kubernetes ต้องยังอยู่ใน standard support ไม่อย่างนั้นค่า cluster แพงขึ้น 6 เท่า"
  type        = string
  default     = "1.37"
}

variable "name" {
  description = "ชื่อ cluster และคำขึ้นต้นของทุกอย่าง"
  type        = string
  default     = "lean-devops-eks"
}
