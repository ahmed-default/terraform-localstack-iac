output "environment" {
  description = "Environment this state belongs to."
  value       = var.environment
}

output "region" {
  description = "Region the provider is pointed at."
  value       = var.aws_region
}

output "vpc_id" {
  description = "VPC id."
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "Public subnet id (routes 0.0.0.0/0 to the internet gateway)."
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "Private subnet id (no internet route)."
  value       = aws_subnet.private.id
}

output "public_route_table_id" {
  description = "Route table attached to the public subnet."
  value       = aws_route_table.public.id
}

output "web_security_group_id" {
  description = "Security group attached to the app instance."
  value       = aws_security_group.web.id
}

output "internal_security_group_id" {
  description = "Worker-tier security group, reachable only from the web tier."
  value       = aws_security_group.internal.id
}

output "artifacts_bucket_name" {
  description = "Bucket the app role is scoped to."
  value       = aws_s3_bucket.artifacts.bucket
}

output "artifacts_bucket_arn" {
  description = "ARN of that bucket."
  value       = aws_s3_bucket.artifacts.arn
}

output "app_role_arn" {
  description = "IAM role the instance assumes."
  value       = aws_iam_role.app.arn
}

output "app_instance_profile_name" {
  description = "Instance profile name."
  value       = aws_iam_instance_profile.app.name
}

output "app_instance_id" {
  description = "App instance id."
  value       = aws_instance.app.id
}

output "app_instance_private_ip" {
  description = "Private IP the app instance reports."
  value       = aws_instance.app.private_ip
}

output "worker_instance_id" {
  description = "Worker instance id (private subnet)."
  value       = aws_instance.worker.id
}

output "worker_instance_private_ip" {
  description = "Private IP of the worker instance."
  value       = aws_instance.worker.private_ip
}
