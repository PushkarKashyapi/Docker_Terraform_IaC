
# PRIVATE ECR REPOSITORY

resource "aws_ecr_repository" "secure_vault" {

  name                 = "secure-vault"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = "secure-vault"
    Environment = "production"
    Project     = "production-aws-devops"
  }
}


# ECR LIFECYCLE POLICY

resource "aws_ecr_lifecycle_policy" "secure_vault" {

  repository = aws_ecr_repository.secure_vault.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1

        description = "Delete untagged images older than 7 days"

        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }

        action = {
          type = "expire"
        }
      }
    ]
  })
}
