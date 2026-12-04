variable "region" {
  type    = string
  default = "us-east-1"
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "public_key_path" {
  type    = string
  default = "~/.ssh/tictactest-aws.pub"
}

variable "ssh_allowed_cidr" {
  type        = string
  description = "IP range allowed to connect via SSH, for example 203.0.113.7/32"
}

variable "ttyd_version" {
  type    = string
  default = "1.7.7"
}

variable "ttyd_sha256" {
  type    = string
  default = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55"
}

variable "github_repo" {
  type    = string
  default = "kjn09/450-tictactest-mvk"
}