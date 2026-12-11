// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

data "aws_eks_cluster" "spoke" {
  name = "tmhs-eks-prd"
}
provider "kubernetes" {
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.spoke.certificate_authority[0].data)
  host                   = data.aws_eks_cluster.spoke.endpoint
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    args = [
      "eks",
      "get-token",
      "--cluster-name",
      "tmhs-eks-prd",
      "--region",
      "us-east-1",
      "--role-arn",
      "arn:aws:iam::333333333333:role/tmdb-deploy",
    ]
    command = "aws"
  }
}
