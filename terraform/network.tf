# Ask AWS which AZs exist in this region, then take the first two
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.project}-vpc"
  cidr = var.vpc_cidr
  azs  = local.azs

  public_subnets   = ["10.0.1.0/24", "10.0.2.0/24"]   # ALB, NAT, bastion
  private_subnets  = ["10.0.11.0/24", "10.0.12.0/24"] # web tier (ASG)
  database_subnets = ["10.0.21.0/24", "10.0.22.0/24"] # RDS

  create_database_subnet_group = true

  # Private instances need outbound internet (apt install) through a NAT.
  # One NAT keeps lab cost down; production uses one per AZ for resilience.
  enable_nat_gateway = true
  single_nat_gateway = true

  enable_dns_hostnames = true
  enable_dns_support   = true
}
