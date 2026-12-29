data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# AMI lookup (Amazon Linux 2)
data "aws_ami" "amzn_linux_2" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-ebs"]
  }
}

locals {
  # Determine which DNS config to use: dns variable takes precedence, fall back to old vars
  dns_config = var.dns != null ? var.dns : (var.domain_name != null && var.route53_zone_id != null ? {
    hosted_zone = var.route53_zone_id
    fqdn        = var.domain_name
  } : null)
  # Determine if we should update DNS
  update_dns  = local.dns_config != null
}

# IAM policy for Route53 updates (conditionally created)
resource "aws_iam_policy" "route53_update" {
  count = local.update_dns ? 1 : 0

  name        = "${var.name}-route53-update"
  description = "Policy to update Route53 record"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "route53:ChangeResourceRecordSets",
          "route53:GetChange",
          "route53:GetHostedZone"
        ]
        Effect   = "Allow"
        Resource = "arn:aws:route53:::hostedzone/${local.dns_config.hosted_zone}"
      },
      {
        Action = [
          "route53:ListResourceRecordSets"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.name}-route53-update"
  })
}

# AutoScaling Group Service
module "asg" {
  source = "../asg-service"

  name          = var.name
  ami           = var.ami_id != "" ? var.ami_id : data.aws_ami.amzn_linux_2.id
  instance_type = var.instance_type

  network = {
    vpc     = var.vpc_id
    subnets = var.subnet_ids

    # No SSH ingress - use SSM for access
    ingresses = []
  }

  # Single instance ASG
  capacity = {
    initial = 1
    min     = 1
    max     = 1
  }

  # Run the headscale setup script via user_data
  user_data = {
    pre_env = <<-EOF
              # Install headscale
              curl -fsSL https://headscale.com/install.sh | sh

              # Start headscale and login with auth key
              headscale up \
                --auth-key=${var.headscale_auth_key} \
                --tags=${join(",", var.headscale_tags)} \
                --hostname=${var.name}

              # Wait for headscale to be ready
              while [ -z "$(headscale ip -4)" ]; do
                sleep 5
              done

              # Get headscale IP
              HEADSCALE_IP=$(headscale ip -4)
              echo "$(date): HeadScale setup complete. IP: $HEADSCALE_IP"

              # Update Route53 record if dns config is provided
              %{ if local.update_dns ~}
              aws route53 change-resource-record-sets \
                --hosted-zone-id ${local.dns_config.hosted_zone} \
                --change-batch '{
                  "Changes": [{
                    "Action": "UPSERT",
                    "ResourceRecordSet": {
                      "Name": "${local.dns_config.fqdn}",
                      "Type": "A",
                      "TTL": 60,
                      "ResourceRecords": [{"Value": "'"$HEADSCALE_IP"'"}]
                    }
                  }]'
              %{ endif ~}
              EOF
  }

  # Attach AWS SSM managed policy for SSM access plus Route53 policy if needed
  managed_policies = concat(
    ["arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"],
    local.update_dns ? [aws_iam_policy.route53_update[0].arn] : []
  )

  tags = var.tags
}
