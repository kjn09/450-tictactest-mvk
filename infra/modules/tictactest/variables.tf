variable "environment" {
  type        = string
  description = "Name der Umgebung (staging oder prod). Landet in der Instanz als TICTACTEST_ENV."
}

variable "key_name" {
  type        = string
  description = "Name des AWS-Schluesselpaars (pro Umgebung eindeutig)"
}

variable "security_group_name" {
  type        = string
  description = "Name der Security Group (pro Umgebung eindeutig)"
}

variable "instance_name" {
  type        = string
  description = "Wert des Tags Name der Instanz"
}

variable "eip_name" {
  type        = string
  description = "Wert des Tags Name der Elastic IP"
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
  default     = null
  description = "IP-Bereich, der per SSH verbinden darf, zum Beispiel 203.0.113.7/32. null = kein SSH-Zugang von aussen."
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
