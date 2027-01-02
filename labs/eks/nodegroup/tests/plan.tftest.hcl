mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/test" }
  }
  mock_resource "aws_launch_template" {
    defaults = { id = "lt-0123456789abcdef0", latest_version = 1 }
  }
}

variables {
  cluster_name = "test"
  subnet_ids   = ["subnet-0a", "subnet-0b"]
}

run "nodes_are_safe_and_complete" {
  command = apply

  assert {
    condition     = aws_launch_template.node.metadata_options[0].http_tokens == "required" && aws_launch_template.node.metadata_options[0].http_put_response_hop_limit == 1
    error_message = "Pod ต้องเรียก metadata ของเครื่องไม่ได้"
  }

  assert {
    condition     = aws_eks_node_group.main.scaling_config[0].min_size >= 2
    error_message = "ต้องมีอย่างน้อย 2 เครื่อง"
  }

  assert {
    condition     = length(aws_eks_addon.before_nodes) == 3
    error_message = "ขาดส่วนเสริมพื้นฐาน"
  }
}
