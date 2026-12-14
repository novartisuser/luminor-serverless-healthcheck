# Labels - consistent naming/tagging

resource_vars = {
  appname     = "luminor-healthcheck"
  region      = "eu-north-1"
  attributes  = []
  environment = "shared"
  label_order = ["appname", "environment"]
}

# GitHub configuration

github_repository    = "novartisuser/luminor-serverless-healthcheck"
github_owner_id      = "174642875"
github_repository_id = "1495120173"

environments = ["staging", "prod"]