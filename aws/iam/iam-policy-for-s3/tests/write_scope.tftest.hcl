# The real provider renders the policy document. No AWS call is made at plan time.
provider "aws" {
  region                      = "eu-central-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

run "write_access_covers_admin_projects_only" {
  command = plan

  variables {
    username = "jane"
    project_access = {
      developer = {
        production = ["bar"]
      }
      admin = {
        staging = ["foo"]
      }
    }
  }

  assert {
    condition = toset(flatten([
      for statement in jsondecode(aws_iam_policy.s3[0].policy).Statement : flatten([statement.Resource])
      if contains(flatten([statement.Action]), "s3:PutObject")
      ])) == toset([
      "arn:aws:s3:::foo-staging-storage",
      "arn:aws:s3:::foo-staging-storage/*",
    ])
    error_message = "Write access must cover only the projects where the user is admin."
  }

  assert {
    condition = contains(flatten([
      for statement in jsondecode(aws_iam_policy.s3[0].policy).Statement : flatten([statement.Resource])
      if !contains(flatten([statement.Action]), "s3:PutObject")
    ]), "arn:aws:s3:::bar-production-storage")
    error_message = "Read access must cover the projects where the user is developer."
  }
}
