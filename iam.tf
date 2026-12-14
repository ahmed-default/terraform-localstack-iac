data "aws_iam_policy_document" "app_assume_role" {
  statement {
    sid     = "Ec2AssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${local.name_prefix}-app-role"
  description        = "Role assumed by the app instance. Can only touch its own artifact bucket."
  assume_role_policy = data.aws_iam_policy_document.app_assume_role.json

  tags = {
    Name = "${local.name_prefix}-app-role"
  }
}

# Least privilege: no wildcards on resources, no s3:* and no other service.
# ListBucket is a bucket-level action, object actions need bucket/*.
data "aws_iam_policy_document" "artifacts_rw" {
  statement {
    sid       = "ListArtifactsBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.artifacts.arn]
  }

  statement {
    sid       = "ReadWriteArtifactsObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.artifacts.arn}/*"]
  }
}

resource "aws_iam_role_policy" "artifacts_rw" {
  name   = "artifacts-read-write"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.artifacts_rw.json
}

resource "aws_iam_instance_profile" "app" {
  name = "${local.name_prefix}-app-profile"
  role = aws_iam_role.app.name

  tags = {
    Name = "${local.name_prefix}-app-profile"
  }
}
