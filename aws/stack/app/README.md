# Terraform Module: Stack

This is our stack convention which brings all modules together, including:

- RDS (Postgres DB)
- ECS
  - Compute cluster for hosting docker based apps.
- Elasticache
  - Fully managed, in-memory caching service
- KMS
  - Encryption keys for securing various AWS resources (eg. Secrets Manager, RDS, S3)
- NAT (network address translation)
- S3 buckets (private & public)
- Secrets Manager
- VPC

## Getting Started

1. Refer to the [stack/setup module](stack/setup/README.md) on the pre-setup of stack modules
2. Configure the provider aliases used for cross-region resources. Route 53 Domains operations only run in `us-east-1`.

```terraform
provider "aws" {
  region = "eu-central-1"
}

provider "aws" {
  alias  = "peer"
  region = "eu-central-1"
}

provider "aws" {
  alias  = "us-east-1"
  region = "us-east-1"
}
```

3. Add the following block to your terraform configurations

```terraform
resource "aws_alb_target_group" "facebook" {
  name        = "${local.project}-${local.environment}-facebook"
  port        = 5000
  protocol    = "HTTP"
  vpc_id      = module.vpc.id
  target_type = "ip"

  health_check {
    path                = "/livez"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 25
    interval            = 30
    matcher             = "200,301,302,401,403,404"
  }

  tags = {
    Project     = local.project
    Environment = local.environment
  }
}

module "stack" {
  source = "github.com/dbl-works/terraform//aws/stack/app?ref=main"

  providers = {
    aws           = aws
    aws.peer      = aws.peer
    aws.us-east-1 = aws.us-east-1
  }

  project            = "someproject"
  environment        = "staging"

  # Certificate manager
  domain_name = "my-domain.com"

  # VPC
  vpc_availability_zones = ["eu-central-1a", "eu-central-1b", "eu-central-1c"]

  # NAT -> you get these from the set-up
  #     -> in most cases, you do not need fixed IPs nor a NAT
  #     -> a NAT significantly increases costs.
  public_ips = [
    "123.123.123.123",
    "234.234.234.234",
    "134.134.134.134",
  ]

  # Optional
  region          = "eu-central-1" # Region to deploy the resources
  skip_cloudflare = false # Skip the creation of cloudflare modules
  route53domains_dnssec_enabled = true # Register Cloudflare's KSK with this Route 53-registered domain
  s3_cloudflare_records = {
    cdn = {
      worker_script_name = "serve-cdn"
    }
    app = {
      worker_script_name = "serve-app"
    }
  }
  tls_settings = {
    tls_1_3                  = "on"
    automatic_https_rewrites = "on"
    ssl                      = "strict"
    always_use_https         = "on"
  }

  # S3 Private
  private_buckets_list = [
    # Example of S3 bucket with replicas
    {
      bucket_name                     = "project-staging-apps",
      versioning                      = true,
      primary_storage_class_retention = 0,
      replicas                        = [
        {
          bucket_arn = "arn:aws:s3:::${project}-${environment}-storage-us-east-1"
          kms_arn    = "arn:aws:kms:us-east-1:${account_id}:key/${key_id}"
          region     = "us-east-1"
        }
      ]
    },
    # Example of S3 bucket without replicas
    {
      bucket_name = "project-staging-reports",
      versioning = false,
      primary_storage_class_retention = 10
    }
  ]

  # S3 Public
  public_buckets_list = [
    {
      bucket_name                     = "project-staging-media",
      versioning                      = true,
      primary_storage_class_retention = 0,

      # optional
      replicas = []
    },
  ]

  # KMS
  kms_app_arn                 = "" # output from stack/setup. Used for encrypt elasticache
  grant_access_to_kms_arns    = []
  kms_deletion_window_in_days = 30

  # RDS
  skip_rds                = false # a replicated stack might not need a DB
  rds_skip_final_snapshot = false
  rds_instance_class      = "db.t3.micro"
  rds_engine_version      = "13"
  rds_storage_type        = "gp3"
  rds_allocated_storage   = 100
  rds_multi_az            = true

  ## set these, if you want to create a read-replica instead of a master DB
  ## the master-instance-arn MUST be the ARN of the DB, if the master DB is in
  ## another region. Otherwise, the instance-identifier may be used.
  ## Will create a VPC Peering Resource to allow connections to the master DB;
  ## This stack is the requester, the stack with the main DB is the accepter.
  ## The master-DB KMS key arn must be passed to allow decrypting the master DB.
  rds_is_read_replica               = false
  rds_master_db_instance_arn        = null
  rds_master_db_region              = null
  rds_master_db_vpc_id              = null
  rds_master_db_vpc_cidr_block      = null
  rds_master_db_kms_key_arn         = null
  rds_name                          = null # unique name, shouldn't be necessary if "regional" is set to true
  rds_multi_region_kms_key          = false # set to true for the MASTER stack, so that replicas can create a replica of the key
  rds_allow_from_cidr_blocks        = [] # non-master regions must be granted access to RDS by passing their CIDR block ( vpc-peering enabled! )
  rds_master_nat_route_table_ids    = [] # for the peering connection, pass route tables for public and private subnets

  # ECS
  allow_internal_traffic_to_ports = []
  allow_alb_traffic_to_ports = [5000]
  alb_listener_rules = [
    {
      priority         = 1
      type             = "forward"
      target_group_arn = aws_alb_target_group.facebook.arn
      path_pattern     = ["/facebook/*"]
      host_header      = []
    }
  ]
  alb_ssl_policy                  = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  ssh_load_balancer_enabled       = true
  allowlisted_ssh_ips             = []
  # ECS access has been given to the private S3 bucket created in the stack module
  grant_read_access_to_s3_arns    = []
  grant_write_access_to_s3_arns   = []
  grant_read_access_to_sqs_arns   = []
  grant_write_access_to_sqs_arns  = []
  ecs_custom_policies             = []
  certificate_arn                 = "arn:aws:acm:eu-central-1:xxxxxxxxxxxx:certificate/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx" # Optional, will use the default cert if it is not provided
  additional_certificate_arns     = [
    {
      name = "my-second-domain.test"
      arn  = module.ssl-certificate-second-domain.arn
    }
  ]
  # This is only needed when we want to add additional secrets to the ECS
  secret_arns                     = []
  # appends region to the name (usually ${project}-${environment}) for globally unique names
  regional                        = true
  enable_xray                     = false
  ecs_name                        = null # custom name when convention exceeds 32 chars
  autoscale_metrics_map = {
    web = {
      ecs_min_count = 2 # Optional, default value is 1
      ecs_max_count = 4 # Optional, default value is 30
      metrics = [
        {
          metric_name    = "CPUUtilization"
          statistic      = "Average"
          threshold_up   = 50
          threshold_down = 30
        },
        {
          metric_name    = "MemoryUtilization"
          statistic      = "Average"
          threshold_up   = 50
          threshold_down = 30
        }
      ]
    },
    sidekiq = {
      ecs_max_count = 4
      metrics = [
        {
          metric_name    = "CPUUtilization"
          statistic      = "Average"
          threshold_up   = 50
          threshold_down = 30
        },
        {
          metric_name    = "MemoryUtilization"
          statistic      = "Average"
          threshold_up   = 50
          threshold_down = 30
        }
      ]
    }
  }
  autoscale_params = {
    alarm_evaluation_periods      = 5
    alarm_period                  = 60  # seconds
    datapoints_to_alarm_up        = 3
    datapoints_to_alarm_down      = 3
    cooldown                      = 300 # seconds
    scale_up_adjustment           = 1
    scale_up_lower_bound          = 0
    scale_down_adjustment         = -1
    scale_down_upper_bound        = 0
    ecs_autoscale_role_arn        = "arn:aws:iam::123456789:role/ecs-autoscale"
    sns_topic_arn                 = "arn:aws:sns:us-east-1:175743622168:slack-sns"
    scale_down_treat_missing_data = "breaching"
    scale_up_treat_missing_data   = "missing"
  }

  # Cloudwatch
  cloudwatch_dashboard_view       = "detailed" # default is simple
  enable_cloudwatch_dashboard     = false
  metric_period                   = 60
  alarm_period                    = 120
  alarm_evaluation_periods        = 1
  datapoints_to_alarm             = 2
  cloudwatch_sns_topic_arns       = "arn:aws:sns:eu-central-1:1XXXXXXXXXXX:first-sns-topic" # Required if user want to enable slack notification and has setup slack configuration once, sns_topic_arn can be retrieved from the output in the first time setup
  cloudwatch_custom_metrics       = []
  cloudwatch_elasticache_names    = []
  cloudwatch_database_identifiers = []
  cloudwatch_alb_arn_suffixes     = []
  cloudwatch_cluster_names        = []
  # https://aws.amazon.com/rds/instance-types/
  db_instance_class_memory_in_gb  = 1

  # Elasticache
  skip_elasticache                          = false # optional, will skip the creation of elasticache if set to true
  elasticache_name                          = "sidekiq" # optional, appended to the default "${project}-${environment}"
  elasticache_node_type                     = "cache.t3.micro"
  elasticache_replicas_per_node_group       = 1
  elasticache_shards_per_replication_group  = 1
  elasticache_snapshot_retention_limit      = 0
  elasticache_parameter_group_name          = "default.redis6.x.cluster.on" # "default.redis6.x" for non-cluster mode
  elasticache_data_tiering_enabled          = false # see the README in the Elasticache Module
  elasticache_multi_az_enabled              = true
  elasticache_maxmemory_policy              = "noeviction"
  elasticache_cluster_mode                  = false
  elasticache_automatic_failover_enabled    = true
  elasticache_node_count                    = 1
  elasticache_transit_encryption_enabled    = true # changing this force a replacement of the elasticache cluster

  # vpc
  vpc_cidr_block     = "10.0.0.0/16"
  vpc_peering        = false # automatically set to "true" if "rds_is_read_replica" is "true".
  remote_cidr_blocks = [] # for peering connections
}
```

### Removing the public SSH load balancer

Set `ssh_load_balancer_enabled = false` to omit the public SSH Network Load Balancer, listener, target group, port 22 rule, and bastion DNS record.
Leave `allowlisted_ssh_ips` empty. This setting does not disable ECS Exec or Session Manager.

For existing stacks, remove service dependencies before Terraform deletes the SSH target group.
Otherwise, the next deployment can fail when it looks up `<project>-<env>-ssh`.

1. In the deployment stack, set `with_load_balancer = false` on the bastion service or remove the service. Apply the deployment stack.
2. In the app stack, set `ssh_load_balancer_enabled = false` and `allowlisted_ssh_ips = []`. Apply the app stack.
3. Remove any DNS records outside this stack that point to the old load balancer.

### Adopting an existing DNSSEC key

`route53domains_dnssec_enabled` defaults to `false` so existing domains with manually registered DNSSEC keys do not attempt to create duplicates. Import the existing key before enabling it:

```shell
terraform import 'module.stack.module.route53domains_dnssec[0].aws_route53domains_delegation_signer_record.main' 'example.com,DNSSEC_KEY_ID'
```

Find `DNSSEC_KEY_ID` under Route 53 → Registered domains → the domain → DNSSEC keys, or with:

```shell
aws route53domains get-domain-detail --region us-east-1 --domain-name example.com
```

Do not remove the registrar key and disable Cloudflare DNSSEC in the same apply. Remove the registrar key first, keep Cloudflare signing enabled until the DS TTL has expired (Route 53 recommends up to three days), and only then disable or destroy Cloudflare DNSSEC. Key replacement also requires an overlap period; see the [Route 53 Domains DNSSEC module documentation](../../route53domains-dnssec/README.md#safe-key-replacement-and-removal).

### Securing the Cloudflare-to-ALB connection

Use a custom Cloudflare Authenticated Origin Pulls certificate so the ALB trusts your Cloudflare zone rather than Cloudflare's shared global client certificate:

```terraform
alb_mtls_ca_certificates_pem = file("${path.root}/certificates/cloudflare-aop-root-ca.crt")
alb_mtls_mode                = "passthrough"

authenticated_origin_pull = {
  enabled     = true
  certificate = file("${path.root}/certificates/cloudflare-aop-client.crt")
  private_key = file("${path.root}/certificates/cloudflare-aop-client.key")
}
```

Deploy Cloudflare and ALB passthrough mode first, verify that Cloudflare presents the client certificate, and then change `alb_mtls_mode` to `"verify"`. Passthrough is diagnostic only; the ALB does not authenticate the certificate until verify mode is active.

The Cloudflare provider stores the client private key in Terraform state. Use an encrypted remote backend with tightly restricted access. Keep the encrypted CA private key outside Terraform in the restricted administrator vault.

The custom Cloudflare client certificate expires and must be rotated. Store the encrypted CA key and its passphrase in the restricted `${project}/terraform/${environment}` vault, configure Cloudflare's AOP expiration notification, and use `script/rotate-mtls-certificates.sh` from the project's CI workflow to issue a replacement leaf certificate before expiry. With Terraform 1.11 and a compatible AWS provider, use write-only arguments to upload the vault values and an ephemeral resource to read them without persisting them in state. See the [ALB mTLS module documentation](../../alb-mtls/README.md#upload-without-storing-the-values-in-terraform-state) for copy-pasteable setup and the complete rotation workflow.

```terraform
# output.tf

output "database_url" {
  value = module.stack.database_url
}

output "redis_url" {
  value = module.stack.redis_url
}

# Security groups and route tables, for linking with other resources
output "alb_security_group_id" {
  value = module.stack.alb_security_group_id
}
output "ecs_security_group_id" {
  value = module.stack.ecs_security_group_id
}

output "subnet_public_ids" {
  value = module.stack.subnet_public_ids
}

output "subnet_private_ids" {
  value = module.stack.subnet_private_ids
}

output "nat_route_table_ids" {
  value = module.stack.nat_route_table_ids
}

# Target groups, for use in deployments
output "alb_target_group_ecs_arn" {
  value = module.stack.alb_target_group_ecs_arn
}
output "nlb_target_group_ecs_arn" {
  value = module.stack.nlb_target_group_ecs_arn
}

# When launching a stack with a read replica
output "accept_status-requester" {
  value = module.stack.accept_status-requester
}

output "accept_status-accepter" {
  value = module.stack.accept_status-accepter
}

output "rds_kms_key_arn" {
  value = module.stack.rds_kms_key_arn
}
```


3. Add the following terraform output to the AWS secret manager
- redis_url
- database_url
