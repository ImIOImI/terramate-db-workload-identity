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
      "tmhs-eks-ci-dev",
      "000000000098",
      "arn:aws:iam::000000000098:role/tmdb-deploy",
    ]
    command = "../../../../../../../make/eks-token.sh"
    env = {
      MINISTACK_ENDPOINT = "http://localhost:4566"
    }
  }
}
