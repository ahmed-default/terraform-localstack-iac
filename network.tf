resource "aws_vpc" "main" {
  #checkov:skip=CKV2_AWS_11:VPC flow logs need a CloudWatch log group plus a delivery role. LocalStack keeps no logs and the lab gains nothing.

  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

# Public subnet: reachable from the internet gateway.
resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidr
  availability_zone = var.availability_zones[0]

  # No public IPs are handed out. The subnet is "public" because of its route,
  # not because instances are exposed; a load balancer would sit in front of it.
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-public"
    Tier = "public"
  }
}

# Private subnet: no route off the VPC at all.
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.availability_zones[1]

  tags = {
    Name = "${local.name_prefix}-private"
    Tier = "private"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# The private route table exists and is empty on purpose. A NAT gateway would
# cost about 0.045 USD/hour plus data charges, which breaks the zero-cost rule
# for this project. Egress for the private tier is a documented next step.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-private-rt"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# The default security group is replaced by an empty one so nothing can use the
# allow-all rule AWS creates with every VPC.
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-default-sg-unused"
  }
}

resource "aws_security_group" "web" {
  name        = "${local.name_prefix}-web-sg"
  description = "App tier: HTTP from inside the VPC only."
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-web-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "App port from the allowed CIDR (default: inside the VPC)"
  cidr_ipv4         = var.allowed_app_cidr
  from_port         = 8080
  to_port           = 8080
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "web_all" {
  security_group_id = aws_security_group.web.id
  description       = "Outbound HTTPS for package and API calls"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# Internal tier: the worker instance in the private subnet. Its only ingress is
# the web security group, and it has no route to the internet.
resource "aws_security_group" "internal" {
  name        = "${local.name_prefix}-internal-sg"
  description = "Worker tier: reachable only from the web tier."
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-internal-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "internal_from_web" {
  security_group_id            = aws_security_group.internal.id
  description                  = "Worker port, reachable from the web security group only"
  referenced_security_group_id = aws_security_group.web.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}
