terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
provider "aws" {
  region = var.region
}
data "aws_availability_zones" "available" {
  state = "available"
}
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"
  name = "${var.name}-vpc"
  cidr = "10.40.0.0/16"
  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  private_subnets = ["10.40.1.0/24", "10.40.2.0/24"]
  public_subnets  = ["10.40.101.0/24", "10.40.102.0/24"]
  enable_nat_gateway = true
  single_nat_gateway = true
  enable_dns_hostnames = true
  tags = { Project = "CloudPulse", Environment = "event-demo" }
}
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"
  cluster_name    = "${var.name}-eks"
  cluster_version = "1.32"
  cluster_endpoint_public_access = true
  cluster_endpoint_public_access_cidrs = var.admin_cidr_blocks
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  eks_managed_node_groups = {
    demo = {
      instance_types = [var.instance_type]
      min_size       = 2
      max_size       = 2
      desired_size   = 2
    }
  }
  tags = { Project = "CloudPulse", Environment = "event-demo" }
}
