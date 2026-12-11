// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "random_password" "master" {
  length  = 32
  special = false
}
resource "aws_secretsmanager_secret" "master" {
  name_prefix = "tmdb-ci-dev-orders-master-"
}
resource "aws_secretsmanager_secret_version" "master" {
  secret_id = aws_secretsmanager_secret.master.id
  secret_string = jsonencode({
    username = "dbadmin"
    password = random_password.master.result
  })
}
resource "aws_db_instance" "this" {
  allocated_storage                   = 20
  apply_immediately                   = true
  backup_retention_period             = 1
  db_name                             = "orders"
  db_subnet_group_name                = aws_db_subnet_group.this.name
  deletion_protection                 = false
  engine                              = "postgres"
  engine_version                      = "17.6"
  final_snapshot_identifier           = null
  iam_database_authentication_enabled = true
  identifier                          = "tmdb-ci-dev-orders"
  instance_class                      = "db.t4g.micro"
  max_allocated_storage               = 50
  multi_az                            = false
  password                            = random_password.master.result
  performance_insights_enabled        = false
  publicly_accessible                 = false
  skip_final_snapshot                 = true
  storage_encrypted                   = true
  storage_type                        = "gp3"
  username                            = "dbadmin"
  vpc_security_group_ids = [
    aws_security_group.db.id,
  ]
}
locals {
  master_secret_arn = aws_secretsmanager_secret_version.master.secret_arn
}
