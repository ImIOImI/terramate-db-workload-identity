// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

data "aws_eks_cluster" "target" {
  name = "tmhs-eks-dev"
}
data "aws_subnets" "private" {
  tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
  filter {
    name = "vpc-id"
    values = [
      data.aws_eks_cluster.target.vpc_config[0].vpc_id,
    ]
  }
}
resource "aws_db_subnet_group" "this" {
  name       = "tmdb-dev-orders"
  subnet_ids = data.aws_subnets.private.ids
}
resource "aws_security_group" "db" {
  description = "PostgreSQL access for pods on tmhs-eks-dev"
  name        = "tmdb-dev-orders-db"
  vpc_id      = data.aws_eks_cluster.target.vpc_config[0].vpc_id
}
resource "aws_vpc_security_group_ingress_rule" "from_cluster" {
  from_port                    = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = data.aws_eks_cluster.target.vpc_config[0].cluster_security_group_id
  security_group_id            = aws_security_group.db.id
  to_port                      = 5432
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
  iam_database_authentication_enabled = true
  identifier                          = "tmdb-dev-orders"
  instance_class                      = "db.t4g.micro"
  manage_master_user_password         = true
  publicly_accessible                 = false
  skip_final_snapshot                 = true
  storage_encrypted                   = true
  storage_type                        = "gp3"
  username                            = "dbadmin"
  vpc_security_group_ids = [
    aws_security_group.db.id,
  ]
}
