##### Tagging #####
resource_vars = {
  appname     = "health-check"
  region      = "eu-north-1"
  attributes  = []
  environment = "shared"
  label_order = ["environment", "appname"]
}

##### GitHub Configuration #####
github_repository    = "novartisuser/luminor-serverless-healthcheck"
github_owner_id      = "174642875"
github_repository_id = "1495120173"

##### Deployment Environments #####
environments = ["staging", "prod"]
