## IAM for deploy bot

Creates a IAM user "deploy-bot" with organization wide access to:
* push images to ECR
* deploy apps to ECS
* sync files to S3


```terraform
module "deploy-bot" {
  source = "github.com/dbl-works/terraform//aws/iam/iam-for-deploy-bot?ref=main"

  # optional
  passable_role_arns = [
    "arn:aws:iam::*:role/*-lambda-role",
    "arn:aws:iam::*:role/ecs-task-execution-*",
  ]
}
```

`passable_role_arns` limits `iam:PassRole` for Lambda deploys. Add the ARN of each function role that has a different name.
The managed policy `AmazonECS_FullAccess` still lets the deploy bot pass each role to ECS tasks.

* :warning: this has potential to be cleaned up
* :warning: `deploy-bot-secrets-readonly` **might** require exact ARNs, unsure if wildcard is permitted here
