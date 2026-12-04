variable "image_uri" {
  description = "ECR image URI for Secure Vault"
  type        = string
}

variable "mongo_uri" {
  description = "MongoDB connection string"
  type        = string
  sensitive   = true
}

variable "ecr_repository_url" {
  type    = string
  default = "114749311450.dkr.ecr.us-east-1.amazonaws.com/secure-vault"
}

variable "image_tag" {
  type    = string
  default = "v3"
}
