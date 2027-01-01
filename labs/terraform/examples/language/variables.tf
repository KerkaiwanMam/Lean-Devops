variable "environment" {
  description = "ชื่อ environment ใช้ในชื่อและ tag"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment ต้องเป็น dev หรือ prod"
  }
}

variable "cidr" {
  description = "ช่วง IP ของ VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "subnets" {
  description = "ชื่อ subnet, ลำดับ AZ และเลขช่องที่สามของ IP"
  type = map(object({
    zone   = number
    number = number
  }))
  default = {
    public-a  = { zone = 0, number = 1 }
    public-b  = { zone = 1, number = 2 }
    private-a = { zone = 0, number = 11 }
    private-b = { zone = 1, number = 12 }
  }
}
