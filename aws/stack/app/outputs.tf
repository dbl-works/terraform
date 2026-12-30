output "database_url" {
  value = var.skip_rds ? "" : module.rds[0].database_url
}

output "database_arn" {
  value = var.skip_rds ? "" : module.rds[0].database_arn
}

output "redis_url" {
  value = var.skip_elasticache ? [] : module.elasticache[0].endpoint
}

output "vpc_id" {
  value = module.vpc.id
}

# Security groups and route tables, for linking with other resources
output "alb_security_group_id" {
  value = module.ecs.alb_security_group_id
}

output "ecs_security_group_id" {
  value = module.ecs.ecs_security_group_id
}

output "rds_security_group_id" {
  value = var.skip_rds ? "" : module.rds[0].database_security_group_id
}

output "subnet_public_ids" {
  value = module.vpc.subnet_public_ids
}

output "subnet_private_ids" {
  value = module.vpc.subnet_private_ids
}

output "nat_route_table_ids" {
  value = module.nat.aws_route_table_ids
}

# Target groups, for use in deployments
output "alb_target_group_ecs_arn" {
  value = module.ecs.alb_target_group_ecs_arn
}
output "nlb_target_group_ecs_arn" {
  value = module.ecs.nlb_target_group_ecs_arn

  precondition {
    condition     = var.ssh_load_balancer_enabled || length(var.allowlisted_ssh_ips) == 0
    error_message = "Set allowlisted_ssh_ips to [] when ssh_load_balancer_enabled is false."
  }
}


# When launching a stack with a read replica
output "accept_status-requester" {
  value = var.rds_is_read_replica ? join("", module.vpc-peering.*.accept_status-requester) : "VPC peering not enabled."
}

output "accept_status-accepter" {
  value = var.rds_is_read_replica ? join("", module.vpc-peering.*.accept_status-accepter) : "VPC peering not enabled."
}

output "rds_kms_key_arn" {
  value = (var.rds_master_db_kms_key_arn != null || var.skip_rds) ? "KMS ARN only printed for the master DB to be passed to each replica." : join("", module.rds-kms-key.*.arn)
}

output "ecs_cluster_name" {
  value = module.ecs.ecs_cluster_name
}

output "alb_arn_suffix" {
  value = module.ecs.alb_arn_suffix
}

output "alb_dns_name" {
  value = module.ecs.alb_dns_name
}

output "alb_arn" {
  value = module.ecs.alb_arn
}

output "nlb_dns_name" {
  value = module.ecs.nlb_dns_name
}

# DNSSEC outputs a public key that must be added to AWS Route53
output "dnssec_instructions" {
  value = module.cloudflare[*].dnssec_instructions
}

output "dnssec_algorithm" {
  value = module.cloudflare[*].dnssec_algorithm
}

output "dnssec_key_type" {
  value = module.cloudflare[*].dnssec_key_type
}

output "dnssec_flags" {
  value = module.cloudflare[*].dnssec_flags
}

output "dnssec_public_key" {
  value = module.cloudflare[*].dnssec_public_key
}

output "route53domains_dnssec_key_id" {
  description = "Route 53 Domains DNSSEC key ID when registrar-side DNSSEC management is enabled."
  value       = one(module.route53domains_dnssec[*].dnssec_key_id)

  precondition {
    condition     = !(var.route53domains_dnssec_enabled && var.skip_cloudflare)
    error_message = "route53domains_dnssec_enabled requires the Cloudflare module: the stack registers Cloudflare's signing key with Route 53 Domains, so there is no key to register when skip_cloudflare is true. To register another DNS provider's key, use the aws/route53domains-dnssec module directly."
  }
}

output "service_discovery_namespace_id" {
  value = module.ecs.service_discovery_namespace_id
}
