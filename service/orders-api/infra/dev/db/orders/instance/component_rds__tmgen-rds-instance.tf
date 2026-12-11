// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_db_instance" "this" {
  allocated_storage                   = 20
  apply_immediately                   = true
  backup_retention_period             = 3
  db_name                             = "orders"
  db_subnet_group_name                = aws_db_subnet_group.this.name
  deletion_protection                 = false
  engine                              = "postgres"
  engine_version                      = "17.6"
  final_snapshot_identifier           = null
  iam_database_authentication_enabled = true
  identifier                          = "tmdb-dev-orders"
  instance_class                      = "db.t4g.small"
  manage_master_user_password         = true
  max_allocated_storage               = 100
  multi_az                            = false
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
  master_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn
}
