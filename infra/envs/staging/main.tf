# Umgebung staging: ruft das gemeinsame Modul auf. Eigener State (terraform.tfstate in diesem Ordner).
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
      Environment = "staging"
      Project     = "tictactest"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment         = "staging"
  key_name            = "tictactest-key"
  security_group_name = "tictactest-ssh"
  instance_name       = "tictactest-staging"
  eip_name            = "tictactest-staging-eip"
  instance_type       = var.instance_type
  public_key_path     = var.public_key_path
  ssh_allowed_cidr    = var.ssh_allowed_cidr
}

# Die bestehende Umgebung (frueher Root-Modul in infra/) wird zu staging.
# Die moved-Bloecke sagen OpenTofu: Diese Ressourcen heissen jetzt anders, es sind dieselben.
# Sie koennen nach dem ersten erfolgreichen apply stehen bleiben oder entfernt werden.
moved {
  from = aws_key_pair.tictactest
  to   = module.tictactest.aws_key_pair.tictactest
}

moved {
  from = aws_security_group.ssh
  to   = module.tictactest.aws_security_group.ssh
}

moved {
  from = aws_instance.tictactest
  to   = module.tictactest.aws_instance.tictactest
}

moved {
  from = aws_eip.tictactest
  to   = module.tictactest.aws_eip.tictactest
}
