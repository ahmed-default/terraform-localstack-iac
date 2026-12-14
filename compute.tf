# Web tier: sits in the public subnet, reachable on 8080 from inside the VPC.
resource "aws_instance" "app" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.app.name

  #checkov:skip=CKV_AWS_126:LocalStack 3.8 answers MonitorInstances with a 501, so detailed monitoring is on only for real AWS (monitoring = !var.use_localstack).
  # LocalStack 3.8 answers MonitorInstances with a 501 (not implemented), so
  # detailed monitoring is only switched on for real AWS.
  monitoring    = !var.use_localstack
  ebs_optimized = true

  # IMDSv2 only: a request without a session token is rejected.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # LocalStack 3.8 cannot serve the root block device read: the provider fails
  # with "collecting instance settings: couldn't find resource"
  # (localstack#6062). The block is emitted only when targeting real AWS.
  dynamic "root_block_device" {
    for_each = var.use_localstack ? [] : [1]
    content {
      volume_type = "gp3"
      volume_size = var.root_volume_size
      encrypted   = true
    }
  }

  user_data = <<-EOT
    #!/bin/bash
    # Records which bucket this instance is allowed to use, so the box can be
    # checked without reading the Terraform state.
    echo "${aws_s3_bucket.artifacts.bucket}" > /etc/artifacts-bucket
  EOT

  tags = {
    Name = "${local.name_prefix}-app"
    Tier = "web"
  }
}

# Worker tier: private subnet, no route to the internet, reachable only from the
# web security group. Same least-privilege role as the app instance.
resource "aws_instance" "worker" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.internal.id]
  iam_instance_profile   = aws_iam_instance_profile.app.name

  #checkov:skip=CKV_AWS_126:LocalStack 3.8 answers MonitorInstances with a 501, so detailed monitoring is on only for real AWS (monitoring = !var.use_localstack).
  # LocalStack 3.8 answers MonitorInstances with a 501 (not implemented), so
  # detailed monitoring is only switched on for real AWS.
  monitoring    = !var.use_localstack
  ebs_optimized = true

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # LocalStack 3.8 cannot serve the root block device read: the provider fails
  # with "collecting instance settings: couldn't find resource"
  # (localstack#6062). The block is emitted only when targeting real AWS.
  dynamic "root_block_device" {
    for_each = var.use_localstack ? [] : [1]
    content {
      volume_type = "gp3"
      volume_size = var.root_volume_size
      encrypted   = true
    }
  }

  tags = {
    Name = "${local.name_prefix}-worker"
    Tier = "worker"
  }
}
