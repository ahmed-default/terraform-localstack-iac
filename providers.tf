# One provider block, two targets.
#
# With use_localstack = true (the default) every AWS API call goes to the
# LocalStack container on localhost. With use_localstack = false the same code
# talks to real AWS using the normal credential chain. Nothing else changes.
provider "aws" {
  region = var.aws_region

  # LocalStack accepts any credentials, but the AWS SDK still refuses to sign a
  # request without them. With use_localstack = false these are null and the
  # provider falls back to environment variables / shared config / instance role.
  access_key = var.use_localstack ? "test" : null
  secret_key = var.use_localstack ? "test" : null

  # These calls hit real AWS control-plane endpoints that LocalStack does not
  # emulate faithfully, so they are skipped only when targeting LocalStack.
  skip_credentials_validation = var.use_localstack
  skip_metadata_api_check     = var.use_localstack
  skip_region_validation      = var.use_localstack
  skip_requesting_account_id  = var.use_localstack

  # LocalStack serves S3 path-style: http://localhost:4566/<bucket>/<key>
  s3_use_path_style = var.use_localstack

  # Redirect only the services this stack uses. With use_localstack = false the
  # block does not exist at all, so the provider uses the real AWS endpoints.
  dynamic "endpoints" {
    for_each = var.use_localstack ? [1] : []
    content {
      ec2 = var.localstack_endpoint
      iam = var.localstack_endpoint
      s3  = var.localstack_endpoint
      sts = var.localstack_endpoint
    }
  }

  default_tags {
    tags = local.common_tags
  }
}
