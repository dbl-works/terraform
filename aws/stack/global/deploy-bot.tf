module "deploy-bot" {
  source = "../../iam//iam-for-deploy-bot"

  passable_role_arns = var.deploy_bot_passable_role_arns
}
