output "instance_id" {
  description = "ID der EC2-Instanz (wird von der Pipeline fuer SSM gebraucht)"
  value       = aws_instance.tictactest.id
}

output "public_ip" {
  description = "Feste oeffentliche Adresse (Elastic IP)"
  value       = aws_eip.tictactest.public_ip
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/tictactest-aws ec2-user@${aws_eip.tictactest.public_ip}"
}

output "console_url" {
  value = "http://${aws_eip.tictactest.public_ip}:8080/"
}

output "version_url" {
  value = "http://${aws_eip.tictactest.public_ip}:8080/version.txt"
}

output "frontend_url" {
  value = "http://${aws_eip.tictactest.public_ip}/"
}

output "security_group_id" {
  description = "ID der Security Group (fuer den Nachweis der Umgebungspruefung)"
  value       = aws_security_group.ssh.id
}
