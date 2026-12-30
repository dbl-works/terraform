module "cloudflare" {
  source = "../../../cloudflare/zone"
  count  = var.skip_cloudflare ? 0 : 1

  depends_on = [
    module.ecs,
    module.s3-frontend,
  ]

  domain                = var.domain_name
  alb_dns_name          = module.ecs.alb_dns_name
  s3_cloudflare_records = var.s3_cloudflare_records

  # optional
  bastion_enabled           = var.ssh_load_balancer_enabled
  tls_settings              = var.tls_settings
  hsts_settings             = var.hsts_settings
  bastion_public_dns        = module.ecs.nlb_dns_name
  authenticated_origin_pull = var.authenticated_origin_pull
}
