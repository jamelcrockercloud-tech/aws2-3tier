resource "aws_db_instance" "mysql" {
  identifier     = "${var.project}-mysql"
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = "db.t3.micro"

  allocated_storage = 20
  storage_type      = "gp2"

  db_name  = "appdb"
  username = var.db_username
  password = var.db_password

  # Network placement: private DB subnets, DB security group, NO public IP
  db_subnet_group_name   = module.vpc.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false

  # Multi-AZ = a standby copy in the second AZ. It is NOT free-tier eligible and
  # roughly doubles cost. Flip to true to demo it, then destroy promptly.
  multi_az = false

  # Lab settings so destroy is fast and clean. Production: keep snapshots + protection.
  backup_retention_period = 1
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true
}
