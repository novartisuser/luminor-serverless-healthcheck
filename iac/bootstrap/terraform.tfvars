# Labels - consistent naming/tagging

resource_vars = {
  appname     = "luminor-healthcheck"
  region      = "eu-north-1"
  attributes  = []
  environment = "shared"
  label_order = ["appname", "environment"]
}

# GitHub configuration

github_repository = "novartisuser/luminor-serverless-healthcheck"

environments = ["staging", "prod"]