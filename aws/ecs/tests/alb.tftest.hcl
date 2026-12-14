mock_provider "aws" {}

variables {
  project         = "example"
  environment     = "test"
  vpc_id          = "vpc-example"
  alb_subnet_ids  = ["subnet-a", "subnet-b"]
  nlb_subnet_ids  = []
  certificate_arn = "arn:aws:acm:us-east-1::certificate/example"
}

run "connection_logs_disabled_by_default" {
  command = plan

  assert {
    condition     = length(aws_alb.alb.connection_logs) == 0
    error_message = "The ALB must omit connection logs by default."
  }
}

run "connection_logs_use_default_prefix" {
  command = plan

  variables {
    alb_connection_logs = { bucket = "example-connections" }
  }

  assert {
    condition = (
      one(aws_alb.alb.connection_logs).enabled &&
      one(aws_alb.alb.connection_logs).bucket == "example-connections" &&
      one(aws_alb.alb.connection_logs).prefix == "lb-connection-logs"
    )
    error_message = "The ALB must enable connection logs with the default prefix."
  }

  assert {
    condition     = length(aws_alb.alb.access_logs) == 0
    error_message = "Connection logging must not enable access logging."
  }
}

run "connection_logs_are_independent_of_access_logs" {
  command = plan

  variables {
    alb_connection_logs = { bucket = "example-connections", bucket_prefix = "connections" }
    alb_access_logs     = { bucket = "example-access", bucket_prefix = "access" }
  }

  assert {
    condition = (
      one(aws_alb.alb.connection_logs).enabled &&
      one(aws_alb.alb.connection_logs).bucket == "example-connections" &&
      one(aws_alb.alb.connection_logs).prefix == "connections" &&
      one(aws_alb.alb.access_logs).enabled &&
      one(aws_alb.alb.access_logs).bucket == "example-access" &&
      one(aws_alb.alb.access_logs).prefix == "access"
    )
    error_message = "Connection and access logs must use their own buckets and prefixes."
  }
}

run "https_listener_uses_requested_policy" {
  command = plan

  variables {
    alb_ssl_policy = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09"
  }

  assert {
    condition     = aws_alb_listener.https.ssl_policy == var.alb_ssl_policy
    error_message = "The HTTPS listener must use the requested TLS policy."
  }
}
