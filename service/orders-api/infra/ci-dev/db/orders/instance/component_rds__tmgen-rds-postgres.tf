// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

data "aws_eks_cluster" "target" {
  name = "tmhs-eks-ci-dev"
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
  name       = "tmdb-ci-dev-orders"
  subnet_ids = data.aws_subnets.private.ids
}
resource "aws_security_group" "db" {
  description = "PostgreSQL access for pods on tmhs-eks-ci-dev"
  name        = "tmdb-ci-dev-orders-db"
  vpc_id      = data.aws_eks_cluster.target.vpc_config[0].vpc_id
}
resource "aws_vpc_security_group_ingress_rule" "from_cluster" {
  from_port                    = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = data.aws_eks_cluster.target.vpc_config[0].cluster_security_group_id
  security_group_id            = aws_security_group.db.id
  to_port                      = 5432
}
