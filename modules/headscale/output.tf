output "asg" {
  description = "The autoscaling group service"
  value       = module.asg
}

# output "security_group_id" {
#   description = "The security group ID"
#   value       = module.asg.sg_id
# }
