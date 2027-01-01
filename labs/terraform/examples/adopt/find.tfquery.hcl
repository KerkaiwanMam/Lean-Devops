# หาของที่ติด tag ของ lab บท 6
list "aws_vpc" "lab" {
  provider = aws

  config {
    filter {
      name   = "tag:Project"
      values = ["lean-devops-lab"]
    }
  }
}

list "aws_subnet" "lab" {
  provider = aws

  config {
    filter {
      name   = "tag:Project"
      values = ["lean-devops-lab"]
    }
  }
}

list "aws_security_group" "lab" {
  provider = aws

  config {
    filter {
      name   = "tag:Project"
      values = ["lean-devops-lab"]
    }
  }
}
