variable "cidr" {
  description = "ช่วง IP ของ VPC ต้องเป็น /16"
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr, 0)) && endswith(var.cidr, "/16")
    error_message = "cidr ต้องเป็นช่วง IP ขนาด /16 เช่น 10.20.0.0/16"
  }
}

variable "name" {
  description = "ชื่อที่ใช้ขึ้นต้นทุกทรัพยากร"
  type        = string
}

variable "private_subnet_tags" {
  description = "tag เพิ่มของ private subnet เช่นป้ายที่ EKS ใช้หาที่วาง load balancer ภายใน"
  type        = map(string)
  default     = {}
}

variable "public_subnet_tags" {
  description = "tag เพิ่มของ public subnet เช่นป้ายที่ EKS ใช้หาที่วาง load balancer"
  type        = map(string)
  default     = {}
}

variable "zone_count" {
  description = "จำนวน Availability Zone"
  type        = number
  default     = 2

  validation {
    condition     = var.zone_count >= 2 && var.zone_count <= 3
    error_message = "ใช้ 2 หรือ 3 AZ เพราะ load balancer ต้องมีอย่างน้อย 2"
  }
}
