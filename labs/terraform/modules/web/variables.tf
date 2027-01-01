variable "allowed_cidrs" {
  description = "ช่วง IP ที่เปิดเว็บได้"
  type        = set(string)

  validation {
    condition     = alltrue([for cidr in var.allowed_cidrs : can(cidrhost(cidr, 0))])
    error_message = "ต้องเป็นช่วง IP เช่น 203.0.113.7/32"
  }
}

variable "instance_type" {
  description = "ขนาดเครื่อง"
  type        = string
  default     = "t3.micro"
}

variable "name" {
  description = "ชื่อที่ใช้กับทุกทรัพยากร ไม่เกิน 32 ตัวตามกฎของ load balancer"
  type        = string

  validation {
    condition     = length(var.name) <= 32
    error_message = "name ยาวได้ไม่เกิน 32 ตัว"
  }
}

variable "size" {
  description = "จำนวนเครื่องต่ำสุดและสูงสุด"
  type        = object({ min = number, max = number })

  validation {
    condition     = var.size.min >= 1 && var.size.min <= var.size.max
    error_message = "min ต้องอย่างน้อย 1 และไม่เกิน max"
  }
}

variable "subnet_ids" {
  description = "subnet ของ load balancer และเครื่อง ต้องอยู่คนละ AZ"
  type        = list(string)
}

variable "user_data" {
  description = "script ที่รันตอนเปิดเครื่องครั้งแรก"
  type        = string
}

variable "vpc_id" {
  description = "VPC ที่จะสร้าง"
  type        = string
}
