<!-- BEGIN_TF_DOCS -->
# HeadScale lead server

Creates a headscale lead server as an EC2 autoscaling group with a single instance. The instance automatically installs headscale on startup, joins the tailnet, and optionally updates a Route53 DNS record to point to its public IP.

## Requirements

- A HeadScale auth key (create at https://login.headscale.com/admin/settings/authkeys)
- A VPC with at least one available subnet
- Route53 hosted zone (only if using `dns` or legacy `domain_name`/`route53_zone_id` variables)

## Usage

### Using the new `dns` variable (recommended)

```hcl
module "headscale_lead" {
  source = "github.com/myoolala/terraform-aws//modules/headscale"

  name               = "my-headscale-lead"
  vpc_id             = var.vpc_id
  subnet_id          = var.subnet_id
  headscale_auth_key = var.headscale_auth_key
  
  dns = {
    hosted_zone = var.route53_zone_id
    fqdn        = "lead.example.com"
  }
  
  tags = {
    Environment = "production"
  }
}
```

### Using the legacy `domain_name` and `route53_zone_id` variables

```hcl
module "headscale_lead" {
  source = "github.com/myoolala/terraform-aws//modules/headscale"

  name               = "my-headscale-lead"
  vpc_id             = var.vpc_id
  subnet_id          = var.subnet_id
  headscale_auth_key = var.headscale_auth_key
  domain_name        = "lead.example.com"
  route53_zone_id    = var.route53_zone_id
  
  tags = {
    Environment = "production"
  }
}
```

### Without DNS updates

```hcl
module "headscale_lead" {
  source = "github.com/myoolala/terraform-aws//modules/headscale"

  name               = "my-headscale-lead"
  vpc_id             = var.vpc_id
  subnet_id          = var.subnet_id
  headscale_auth_key = var.headscale_auth_key
  # No dns or domain_name/route53_zone_id - no Route53 updates
  
  tags = {
    Environment = "production"
  }
}
```

## Notes

- The autoscaling group is configured with a desired capacity of 1, but can be temporarily scaled up/down as needed
- The instance will automatically re-register with HeadScale on every restart
- Route53 record is updated via the instance's user data script on first startup (when `dns` or legacy variables are provided)
- The new `dns` variable is preferred over the deprecated `domain_name` and `route53_zone_id` variables
- SSM Session Manager is used for instance access (no SSH access)

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 5.0 |

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 5.0 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_headscale_auth_key"></a> [headscale\_auth\_key](#input\_headscale\_auth\_key) | HeadScale auth key for joining the tailnet | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name for the headscale lead server | `string` | n/a | yes |
| <a name="input_subnet_id"></a> [subnet\_id](#input\_subnet\_id) | Subnet ID where the instance will be deployed | `string` | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | VPC ID where the instance will be deployed | `string` | n/a | yes |
| <a name="input_ami_id"></a> [ami\_id](#input\_ami\_id) | AMI ID to use for the instance (defaults to Amazon Linux 2) | `string` | `""` | no |
| <a name="input_dns"></a> [dns](#input\_dns) | Optional DNS configuration to update a Route53 record with the instance's public IP | <pre>object({<br/>    hosted_zone = string<br/>    fqdn        = string<br/>  })</pre> | `null` | no |
| <a name="input_domain_name"></a> [domain\_name](#input\_domain\_name) | Domain name to update with the headscale IP (deprecated, use dns.fqdn instead) | `string` | `null` | no |
| <a name="input_headscale_tags"></a> [headscale\_tags](#input\_headscale\_tags) | HeadScale tags to apply to the device | `list(string)` | <pre>[<br/>  "tag:lead"<br/>]</pre> | no |
| <a name="input_instance_type"></a> [instance\_type](#input\_instance\_type) | EC2 instance type | `string` | `"t3.micro"` | no |
| <a name="input_route53_zone_id"></a> [route53\_zone\_id](#input\_route53\_zone\_id) | Route53 zone ID for the domain (deprecated, use dns.hosted\_zone instead) | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Default tags to apply to all resources in the module | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_asg_id"></a> [asg\_id](#output\_asg\_id) | The autoscaling group ID |
| <a name="output_instance_id"></a> [instance\_id](#output\_instance\_id) | The instance ID of the lead server |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | The security group ID |
<!-- END_TF_DOCS -->