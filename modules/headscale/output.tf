output "asg_id" {
  description = "The autoscaling group ID"
  value       = module.asg.cluster_id
}

output "instance_id" {
  description = "The instance ID of the lead server"
  value       = length(module.asg.cluster_instances) > 0 ? element(module.asg.cluster_instances, 0) : null
}

output "security_group_id" {
  description = "The security group ID"
  value       = module.asg.sg_id
}
