// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

data "aws_eks_cluster" "spoke" {
  name = "tmhs-eks-ci-dev"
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
      "tmhs-eks-ci-dev",
      "--region",
      "us-east-1",
      "--role-arn",
      "arn:aws:iam::000000000098:role/tmdb-deploy",
      "--endpoint-url",
      "http://localhost:4566",
    ]
    command = "aws"
    env = {
      AWS_ACCESS_KEY_ID     = "000000000098"
      AWS_ENDPOINT_URL_STS  = "http://localhost:4566"
      AWS_SECRET_ACCESS_KEY = "test"
    }
  }
}
variable "ministack_internal_endpoint" {
  description = "set by make ci-deploy"
  type        = string
}
