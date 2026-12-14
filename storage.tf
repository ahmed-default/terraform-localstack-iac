resource "aws_s3_bucket" "artifacts" {
  #checkov:skip=CKV_AWS_18:Access logging needs a second bucket plus ACL handling; this lab bucket holds nothing sensitive and LocalStack keeps no logs.
  #checkov:skip=CKV_AWS_144:Cross-region replication needs a second region and doubles storage; out of scope for a zero-cost lab.
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256) is free. A customer-managed KMS key costs about 1 USD/month per key, which breaks the zero-cost rule. See README.
  #checkov:skip=CKV2_AWS_62:Event notifications are not needed until something consumes the objects.

  bucket        = "${local.name_prefix}-artifacts-${var.bucket_suffix}"
  force_destroy = true

  tags = {
    Name = "${local.name_prefix}-artifacts"
  }
}

resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# LocalStack 3.8 accepts the lifecycle rules but never reports them back, so the
# provider waits three minutes and fails. The resource is created only against
# real AWS; with LocalStack the rules are skipped (see README).
resource "aws_s3_bucket_lifecycle_configuration" "artifacts" {
  count  = var.use_localstack ? 0 : 1
  bucket = aws_s3_bucket.artifacts.id

  rule {
    id     = "expire-old-versions-and-abandoned-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
