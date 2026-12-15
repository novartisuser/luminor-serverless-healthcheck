resource_vars = {
  appname     = "health-check"
  region      = "eu-north-1"
  environment = "staging"
  attributes  = []
  label_order = ["environment", "appname"]
}

vpc_cidr = "10.10.0.0/16"

private_subnets = {
  "eu-north-1a" = "10.10.1.0/24"
  "eu-north-1b" = "10.10.2.0/24"
}

log_retention_days          = 365
deletion_protection_enabled = false

lambda_memory_size          = 128
lambda_timeout              = 10
lambda_reserved_concurrency = 10

api_throttling_rate_limit  = 5
api_throttling_burst_limit = 10

waf_rate_limit = 1000