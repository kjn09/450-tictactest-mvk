# Umgebung prod: ruft das gemeinsame Modul auf. Eigener State (terraform.tfstate in diesem Ordner).
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region

  # Jede Ressource traegt automatisch das Tag Environment.
  default_tags {
    tags = {
      Environment = "prod"
      Project     = "tictactest"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment         = "prod"
  key_name            = "tictactest-prod-key"
  security_group_name = "tictactest-prod-ssh"
  instance_name       = "tictactest-prod"
  eip_name            = "tictactest-prod-eip"
  instance_type       = var.instance_type
  public_key_path     = var.public_key_path
  # Auf prod gibt es keinen SSH-Zugang von aussen (Umgebungsmatrix). Der Wert ist absichtlich fest.
  ssh_allowed_cidr    = null
}
