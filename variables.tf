variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type (t3.micro is free plan eligible)"
  type        = string
  default     = "t3.micro"
}

variable "ssh_cidr" {
  description = "Your public IP in CIDR form, e.g. 203.0.113.5/32. Only this address can SSH in."
  type        = string
}

variable "public_key_path" {
  description = "Path to the SSH public key to upload"
  type        = string
  default     = "~/.ssh/lab-key.pub"
}

variable "app_port" {
  description = "Port the web application listens on"
  type        = number
  default     = 80
}
