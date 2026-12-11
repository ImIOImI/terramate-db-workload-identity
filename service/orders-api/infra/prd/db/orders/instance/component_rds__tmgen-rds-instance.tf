// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_db_instance" "this" {
  allocated_storage                   = 100
  apply_immediately                   = true
  backup_retention_period             = 7
  db_name                             = "orders"
  db_subnet_group_name                = aws_db_subnet_group.this.name
  deletion_protection                 = true
  engine                              = "postgres"
  engine_version                      = "17.6"
  final_snapshot_identifier           = "tmdb-prd-orders-final"
  iam_database_authentication_enabled = true
  identifier                          = "tmdb-prd-orders"
  instance_class                      = "db.m7g.large"
  manage_master_user_password         = true
  max_allocated_storage               = 500
  multi_az                            = true
  performance_insights_enabled        = true
  publicly_accessible                 = false
  skip_final_snapshot                 = false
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
