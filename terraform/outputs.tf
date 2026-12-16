output "alb_url" {
  value = "http://${aws_lb.web.dns_name}"
}

output "bastion_public_ip" {
  value = aws_instance.bastion.public_ip
}

output "db_address" {
  value = aws_db_instance.mysql.address
}

output "db_username" {
  value = aws_db_instance.mysql.username
}

output "asg_name" {
  value = aws_autoscaling_group.web.name
}
