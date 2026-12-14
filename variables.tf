variable "project_name" {
  description = "Short name used as a prefix on every resource."
  type        = string
  default     = "platform"
}

variable "environment" {
  description = "Deployment environment. Drives naming and, through the tfvars file, sizing."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "aws_region" {
  description = "AWS region. LocalStack answers on any region; us-east-1 is its default."
  type        = string
  default     = "us-east-1"
}

variable "use_localstack" {
  description = "true = point every AWS call at LocalStack. false = talk to real AWS with the same code."
  type        = bool
  default     = true
}

variable "localstack_endpoint" {
  description = "Base URL of the LocalStack edge port."
  type        = string
  default     = "http://localhost:4566"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC."
  type        = string
}

variable "public_subnet_cidr" {
  description = "CIDR of the subnet whose route table sends 0.0.0.0/0 to the internet gateway."
  type        = string
}

variable "private_subnet_cidr" {
  description = "CIDR of the subnet with no route to the internet."
  type        = string
}

variable "availability_zones" {
  description = "Two AZs, one per subnet."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Provide exactly two availability zones."
  }
}

variable "instance_type" {
  description = "EC2 instance size. The main dev/prod sizing difference."
  type        = string
}

variable "ami_id" {
  description = "AMI id for the app instance. LocalStack accepts any well-formed id and never boots it."
  type        = string
  default     = "ami-0c02fb55956c7d316"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB."
  type        = number
}

variable "allowed_app_cidr" {
  description = "CIDR allowed to reach the app port. Default keeps it inside the VPC."
  type        = string
}

variable "bucket_suffix" {
  description = "Suffix that makes the artifact bucket name unique (S3 names are global on real AWS)."
  type        = string
}
