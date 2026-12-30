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

run "mfa_enrollment_rejects_long_term_access_keys" {
  command = plan

  assert {
    condition = alltrue([
      for action in ["iam:CreateVirtualMFADevice", "iam:EnableMFADevice"] : length([
        for statement in jsondecode(aws_iam_policy.iam-humans-usage.policy).Statement : statement
        if statement.Effect == "Allow" && contains(flatten([statement.Action]), action)
      ]) > 0
    ])
    error_message = "A user must be able to enroll the own MFA device."
  }

  # aws:MultiFactorAuthPresent is absent from requests signed with a long-term access key.
  assert {
    condition = alltrue([
      for statement in jsondecode(aws_iam_policy.iam-humans-usage.policy).Statement :
      try(statement.Condition.Null["aws:MultiFactorAuthPresent"], "") == "false" || try(statement.Condition.Bool["aws:MultiFactorAuthPresent"], "") == "true"
      if statement.Effect == "Allow" && length(setintersection(flatten([statement.Action]), ["iam:CreateVirtualMFADevice", "iam:EnableMFADevice"])) > 0
    ])
    error_message = "A long-term access key alone must not enroll an MFA device."
  }
}
