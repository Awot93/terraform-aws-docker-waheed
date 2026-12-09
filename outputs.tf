output "public_ip" {
  description = "Public IP of the instance"
  value       = aws_instance.web.public_ip
}

output "app_url" {
  description = "Application address"
  value       = "http://${aws_instance.web.public_ip}:${var.app_port}"
}

output "health_url" {
  description = "Health check address"
  value       = "http://${aws_instance.web.public_ip}:${var.app_port}/health"
}

output "instance_id" {
  description = "Instance ID, used for the reboot test"
  value       = aws_instance.web.id
}
