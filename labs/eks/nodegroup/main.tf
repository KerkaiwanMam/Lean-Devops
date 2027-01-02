# ทางเลือกของ Auto Mode: node group ที่เราดูแลเอง (ตอน 8.14)
# ไฟล์นี้คือสิ่งที่ Auto Mode ทำให้ ใช้กับ cluster ที่ไม่เปิด compute_config
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

variable "cluster_name" {
  description = "cluster ที่มีอยู่แล้ว"
  type        = string
}

variable "subnet_ids" {
  description = "private subnet อย่างน้อย 2 AZ"
  type        = list(string)
}

variable "instance_types" {
  description = "ขนาดเครื่อง มีผลต่อจำนวน Pod ต่อเครื่องด้วย"
  type        = list(string)
  default     = ["t3.medium"]
}

# --- สิทธิ์ของเครื่อง ---
data "aws_iam_policy_document" "node_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "${var.cluster_name}-nodegroup"
  assume_role_policy = data.aws_iam_policy_document.node_trust.json
}

resource "aws_iam_role_policy_attachment" "node" {
  for_each = toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEKS_CNI_Policy",
    "AmazonEC2ContainerRegistryPullOnly",
  ])

  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/${each.key}"
}

# --- เครื่อง ---
resource "aws_launch_template" "node" {
  name_prefix = "${var.cluster_name}-"

  # hop limit 1: Pod เรียก metadata ของเครื่องไม่ถึง จึงขโมยสิทธิ์ของเครื่องไม่ได้
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_type = "gp3"
      volume_size = 30
      encrypted   = true
    }
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name    = var.cluster_name
  node_group_name = "main"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.subnet_ids
  instance_types  = var.instance_types
  ami_type        = "AL2023_x86_64_STANDARD"

  launch_template {
    id      = aws_launch_template.node.id
    version = aws_launch_template.node.latest_version
  }

  # ตัวเลขนี้ไม่ขยับเองตามงาน ต้องติดตั้ง Cluster Autoscaler หรือ Karpenter เพิ่ม
  scaling_config {
    min_size     = 2
    desired_size = 2
    max_size     = 4
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [aws_iam_role_policy_attachment.node, aws_eks_addon.before_nodes]
}

# --- ส่วนเสริมที่ต้องดูแลและอัปเกรดเอง ---
resource "aws_eks_addon" "before_nodes" {
  for_each = toset(["vpc-cni", "kube-proxy", "eks-pod-identity-agent"])

  cluster_name = var.cluster_name
  addon_name   = each.key
}

resource "aws_eks_addon" "coredns" {
  cluster_name = var.cluster_name
  addon_name   = "coredns"

  depends_on = [aws_eks_node_group.main]
}

data "aws_iam_policy_document" "pod_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ebs" {
  name               = "${var.cluster_name}-ebs-csi"
  assume_role_policy = data.aws_iam_policy_document.pod_trust.json
}

resource "aws_iam_role_policy_attachment" "ebs" {
  role       = aws_iam_role.ebs.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEBSCSIDriverPolicyV2"
}

resource "aws_eks_addon" "ebs" {
  cluster_name = var.cluster_name
  addon_name   = "aws-ebs-csi-driver"

  pod_identity_association {
    role_arn        = aws_iam_role.ebs.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [aws_eks_node_group.main]
}

# ยังขาด AWS Load Balancer Controller ซึ่งไม่มีเป็น add-on ต้องติดตั้งด้วย Helm
