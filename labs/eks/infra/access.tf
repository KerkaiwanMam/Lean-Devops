data "aws_caller_identity" "current" {}

# คนในทีมที่ดูได้อย่างเดียว และเห็นเฉพาะ namespace shop
data "aws_iam_policy_document" "viewer_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "viewer" {
  name               = "${var.name}-viewer"
  assume_role_policy = data.aws_iam_policy_document.viewer_trust.json
}

resource "aws_eks_access_entry" "viewer" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.viewer.arn
}

resource "aws_eks_access_policy_association" "viewer" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_eks_access_entry.viewer.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type       = "namespace"
    namespaces = ["shop"]
  }
}

# สิทธิ์ของ Pod: เฉพาะ ServiceAccount greeter ใน shop อ่าน parameter ได้หนึ่งตัว
data "aws_iam_policy_document" "pod_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "greeter" {
  name               = "${var.name}-greeter"
  assume_role_policy = data.aws_iam_policy_document.pod_trust.json
}

resource "aws_ssm_parameter" "greeting" {
  name  = "/${var.name}/greeting"
  type  = "String"
  value = "สวัสดีจาก Parameter Store"
}

data "aws_iam_policy_document" "greeter" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = [aws_ssm_parameter.greeting.arn]
  }
}

resource "aws_iam_role_policy" "greeter" {
  name   = "read-greeting"
  role   = aws_iam_role.greeter.id
  policy = data.aws_iam_policy_document.greeter.json
}

resource "aws_eks_pod_identity_association" "greeter" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "shop"
  service_account = "greeter"
  role_arn        = aws_iam_role.greeter.arn
}
