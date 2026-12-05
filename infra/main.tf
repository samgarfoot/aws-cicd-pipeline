terraform {
  required_version = ">= 1.12.0"

  backend "s3" {
    bucket       = "sam-pipeline-demo-802651590745"
    key          = "infra/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-north-1"
}

resource "aws_s3_bucket" "demo" {
  bucket = "sam-pipeline-demo-802651590745"

  tags = {
    Project   = "CICD Pipeline Demo"
    ManagedBy = "Terraform"
  }
}

