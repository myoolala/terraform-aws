module "vpc" {
  source = "../../../modules/vpc"

  name      = "private-vpc-test"
  ipv4_cidr = "172.31.0.0/16"
  ingress_subnets = [{
    ipv4_cidr = "172.31.0.0/27"
    az        = "us-east-1a"
    },
    {
      ipv4_cidr = "172.31.0.32/27"
      az        = "us-east-1b"
  }]
  compute_subnets = []
}

module "headscale" {
    source = "../../../modules/headscale"

    name = "test"
    vpc_id = module.vpc.vpc_id
    subnet_ids = module.vpc.ingress_subnet_ids
    headscale_auth_key = "umm-idk-a-heckin-good-pupper"

    dns = {
      hosted_zone = "Z1234567890"
      fqdn = "headscale.example.com"
    }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      Environment = "tf-integration-test"
      Billing     = "tf-integration-test"
    }
  }
}