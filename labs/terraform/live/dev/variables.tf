variable "allowed_cidrs" {
  description = "ช่วง IP ที่เปิดเว็บได้ ตอนฝึกใส่ของตัวเองเท่านั้น เช่น [\"203.0.113.7/32\"]"
  type        = set(string)
}

variable "release" {
  description = "ชื่อเวอร์ชันของแอป"
  type        = string
  default     = "v1"
}
