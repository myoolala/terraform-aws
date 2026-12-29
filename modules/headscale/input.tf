variable "name" {
  type        = string
  description = "Name for the headscale lead server"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID where the instance will be deployed"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Subnet ID's where the instance will be deployed"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "ami_id" {
  type        = string
  description = "AMI ID to use for the instance (defaults to Amazon Linux 2)"
  default     = ""
}

variable "headscale_auth_key" {
  type        = string
  description = "HeadScale auth key for joining the tailnet"
  sensitive   = true
}

variable "headscale_tags" {
  type        = list(string)
  description = "HeadScale tags to apply to the device"
  default     = ["tag:lead"]
}

variable "dns" {
  type = object({
    hosted_zone = string
    fqdn        = string
  })
  description = "Optional DNS configuration to update a Route53 record with the instance's public IP"
  default     = null
}

variable "domain_name" {
  type        = string
  description = "Domain name to update with the headscale IP (deprecated, use dns.fqdn instead)"
  default     = null
}

variable "route53_zone_id" {
  type        = string
  description = "Route53 zone ID for the domain (deprecated, use dns.hosted_zone instead)"
  default     = null
}

variable "tags" {
  type        = map(string)
  description = "Default tags to apply to all resources in the module"
  default     = {}
}
