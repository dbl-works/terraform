mock_provider "aws" {}

run "mfa_deactivation_requires_mfa" {
  command = plan

  assert {
    condition = length([
      for statement in jsondecode(aws_iam_policy.iam-humans-usage.policy).Statement : statement
      if statement.Effect == "Allow" && contains(flatten([statement.Action]), "iam:DeactivateMFADevice")
    ]) > 0
    error_message = "A user must be able to deactivate the own MFA device."
  }

  assert {
    condition = alltrue([
      for statement in jsondecode(aws_iam_policy.iam-humans-usage.policy).Statement :
      try(statement.Condition.Bool["aws:MultiFactorAuthPresent"], "") == "true"
      if statement.Effect == "Allow" && contains(flatten([statement.Action]), "iam:DeactivateMFADevice")
    ])
    error_message = "Each statement that allows iam:DeactivateMFADevice must require an MFA-authenticated session."
  }
}
