resource "aws_ecr_repository" "demo" {
  name                 = "${var.name}/demo"
  image_tag_mutability = "IMMUTABLE" # tag เดิมต้องเป็นของเดิมตลอดไป
  force_delete         = true        # เฉพาะ lab: ลบได้ทั้งที่ยังมี image

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "demo" {
  repository = aws_ecr_repository.demo.name
  policy     = file("${path.module}/lifecycle.json")
}
