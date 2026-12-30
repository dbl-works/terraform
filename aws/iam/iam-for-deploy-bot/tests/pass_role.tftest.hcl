mock_provider "aws" {}

run "pass_role_is_scoped" {
  command = plan

  assert {
    condition = length([
      for statement in jsondecode(aws_iam_policy.deploy-bot-lambda-access.policy).Statement : statement
      if contains(flatten([statement.Action]), "iam:PassRole")
    ]) > 0
    error_message = "The deploy bot must be able to pass a role to the functions that it deploys."
  }

  assert {
    condition = alltrue([
      for statement in jsondecode(aws_iam_policy.deploy-bot-lambda-access.policy).Statement :
      !contains(flatten([statement.Resource]), "*") && length(try(statement.Condition.StringEquals["iam:PassedToService"], [])) > 0
      if contains(flatten([statement.Action]), "iam:PassRole")
    ])
    error_message = "iam:PassRole must name the roles and the services that receive them."
  }
}
