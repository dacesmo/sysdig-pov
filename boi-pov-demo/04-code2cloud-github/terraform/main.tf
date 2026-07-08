# Two cheap, real AWS resources for the PoV:
#   1. A security group with PUBLIC INGRESS (the intentional violation Sysdig catches).
#   2. An S3 bucket (a second resource; toggled insecure/secure for extra findings).
# Both are free-tier friendly and apply/destroy in seconds.

data "aws_vpc" "default" {
  default = true
}

# ---------------------------------------------------------------------------
# Resource #1: Security group with public ingress  (C2C2.x, C2C6.x "no public ingress")
# ---------------------------------------------------------------------------
resource "aws_security_group" "demo" {
  name        = "${var.name_prefix}-sg"
  description = "Demo SG for Sysdig IaC scan"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    # VIOLATION when allow_public_ingress=true: open to the entire internet.
    # Sysdig flags this (public ingress / SSH open to 0.0.0.0/0).
    cidr_blocks = var.allow_public_ingress ? ["0.0.0.0/0"] : [var.allowed_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Project = "sysdig-pov"
    Managed = "terraform"
  }
}

# ---------------------------------------------------------------------------
# Resource #2: S3 bucket  (C2C2.1-2.3 insecure IaC: encryption / public access)
# ---------------------------------------------------------------------------
resource "aws_s3_bucket" "demo" {
  bucket_prefix = "${var.name_prefix}-"
  force_destroy = true
  tags = {
    Project = "sysdig-pov"
    Managed = "terraform"
  }
}

# Secure baseline for the bucket so only the SG is the headline finding.
# (Remove/relax these to generate additional S3 findings on demand.)
resource "aws_s3_bucket_public_access_block" "demo" {
  bucket                  = aws_s3_bucket.demo.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "demo" {
  bucket = aws_s3_bucket.demo.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

output "security_group_id" {
  value = aws_security_group.demo.id
}

output "bucket_name" {
  value = aws_s3_bucket.demo.id
}
