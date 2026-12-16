variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "project" {
  description = "Name prefix and tag for every resource"
  type        = string
  default     = "aws2-3tier"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "my_ip_cidr" {
  description = "Your public IP in CIDR form (x.x.x.x/32); set via TF_VAR_my_ip_cidr"
  type        = string
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/aws2-key.pub"
}

variable "db_username" {
  type    = string
  default = "admin"
}

variable "db_password" {
  description = "Set via TF_VAR_db_password; never commit it"
  type        = string
  sensitive   = true # hides it in plan/apply output
}
