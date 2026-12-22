// Allow humans to change their own passwords
resource "aws_iam_policy" "iam-humans-password" {
  name        = "IAMGuestUserChangePassword"
  path        = "/"
  description = "Allow human guests to manage their own credentials"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "iam:ChangePassword",
          "iam:GetLoginProfile"
        ],
        Resource = [
          "arn:aws:iam::*:user/guest/$${aws:username}"
        ]
      },
      {
        Effect = "Allow",
        Action = [
          "iam:GetAccountPasswordPolicy"
        ],
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_group_policy_attachment" "humans-iam-password" {
  group      = aws_iam_group.main.name
  policy_arn = aws_iam_policy.iam-humans-password.arn
}

locals {
  # A leaked access key must not enroll a second MFA device and then open an MFA session with it.
  # The key exists for console sessions and other temporary credentials, with or without MFA.
  # It is absent from requests signed with a long-term access key.
  not_a_long_term_access_key = {
    "Null" : {
      "aws:MultiFactorAuthPresent" : "false"
    }
  }
}

// Allow humans to manage their own credentials
resource "aws_iam_policy" "iam-humans-usage" {
  name        = "IAMGuestHumansUsage"
  path        = "/"
  description = "Allow human guests to manage their own credentials"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowViewAccountInfo",
        Effect = "Allow",
        Action = [
          "iam:GetAccountPasswordPolicy",
          "iam:GetAccountSummary",
          "iam:ListVirtualMFADevices"
        ],
        Resource = "*"
      },
      {
        Sid    = "AllowManageOwnPasswords",
        Effect = "Allow",
        Action = [
          "iam:ChangePassword",
          "iam:GetUser"
        ],
        Resource = "arn:aws:iam::*:user/guest/$${aws:username}"
      },
      {
        Sid    = "AllowManageOwnAccessKeys",
        Effect = "Allow",
        Action = [
          "iam:CreateAccessKey",
          "iam:DeleteAccessKey",
          "iam:GetAccessKeyLastUsed",
          "iam:ListAccessKeys",
          "iam:UpdateAccessKey"
        ],
        Resource = "arn:aws:iam::*:user/guest/$${aws:username}"
      },
      {
        Sid    = "AllowCreateVirtualMFADevice",
        Effect = "Allow",
        Action = [
          "iam:CreateVirtualMFADevice",
        ],
        "Resource" : "arn:aws:iam::*:mfa/*",
        Condition = local.not_a_long_term_access_key
      },
      {
        Sid    = "AllowDeleteVirtualMFADevice",
        Effect = "Allow",
        Action = [
          "iam:DeleteVirtualMFADevice"
        ],
        Resource = "arn:aws:iam::*:mfa/*",
        Condition = {
          "Bool" : {
            "aws:MultiFactorAuthPresent" : "true"
          }
        }
      },
      {
        # A session without MFA must not remove the second factor.
        Sid    = "AllowDeactivateOwnMFADeviceWithMFA",
        Effect = "Allow",
        Action = [
          "iam:DeactivateMFADevice"
        ],
        Resource = "arn:aws:iam::*:user/guest/$${aws:username}",
        Condition = {
          "Bool" : {
            "aws:MultiFactorAuthPresent" : "true"
          }
        }
      },
      {
        Sid       = "AllowEnableOwnMFADevice",
        Effect    = "Allow",
        Action    = ["iam:EnableMFADevice"],
        Resource  = "arn:aws:iam::*:user/guest/$${aws:username}",
        Condition = local.not_a_long_term_access_key
      },
      {
        Sid    = "AllowManageOwnUserMFA",
        Effect = "Allow",
        Action = [
          "iam:GetUser",
          "iam:ListMFADevices",
          "iam:ResyncMFADevice"
        ],
        Resource = "arn:aws:iam::*:user/guest/$${aws:username}"
      }
    ]
  })
}

resource "aws_iam_group_policy_attachment" "iam-humans-usage" {
  group      = aws_iam_group.main.name
  policy_arn = aws_iam_policy.iam-humans-usage.arn
}
