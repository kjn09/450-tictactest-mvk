# Modul: eine komplette TicTacTest-Umgebung (Schluesselpaar, Security Group, Instanz, Elastic IP).
# Das Modul kennt keine Umgebungsnamen. Was sich pro Umgebung unterscheidet, kommt ueber Variablen.
# Provider und Backend werden im Root-Modul der Umgebung (infra/envs/<name>) festgelegt.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}

resource "aws_key_pair" "tictactest" {
  key_name   = var.key_name
  public_key = file(pathexpand(var.public_key_path))
}

resource "aws_security_group" "ssh" {
  name        = var.security_group_name
  description = "Allow SSH"

  # SSH nur, wenn ein Adressbereich angegeben ist. Ohne Angabe (null) gibt es keine SSH-Regel (prod).
  dynamic "ingress" {
    for_each = var.ssh_allowed_cidr == null ? [] : [var.ssh_allowed_cidr]
    content {
      description = "SSH"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  ingress {
    description = "Web-Konsole ueber nginx"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Frontend ueber nginx"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "tictactest" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.tictactest.key_name
  vpc_security_group_ids = [aws_security_group.ssh.id]
  iam_instance_profile   = data.aws_iam_instance_profile.lab.name

  tags = {
    Name = var.instance_name
  }

  lifecycle {
    ignore_changes = [ami]
  }

  user_data = replace(templatefile("${path.module}/user_data.sh.tftpl", {
    ttyd_version = var.ttyd_version
    ttyd_sha256  = var.ttyd_sha256
    github_repo   = var.github_repo
    environment   = var.environment
    banner        = var.environment == "staging" ? "STAGING" : ""
    server_tokens = var.environment == "prod" ? "off" : "on"
  }), "\r\n", "\n")

  user_data_replace_on_change = true
}

resource "aws_eip" "tictactest" {
  domain   = "vpc"
  instance = aws_instance.tictactest.id

  tags = {
    Name = var.eip_name
  }
}
