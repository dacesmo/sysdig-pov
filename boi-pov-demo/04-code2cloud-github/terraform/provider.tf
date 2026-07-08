terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  # Optional but recommended so `main` applies against shared state.
  # backend "s3" {
  #   bucket = "my-tf-state-bucket"
  #   key    = "sysdig-pov/demo.tfstate"
  #   region = "eu-west-1"
  # }
}

provider "aws" {
  region = var.region
}
