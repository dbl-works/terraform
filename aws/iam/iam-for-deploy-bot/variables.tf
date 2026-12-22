variable "passable_role_arns" {
  description = "ARN patterns of the roles that the deploy bot can pass to Lambda and ECS tasks. The default matches the roles that the aws/lambda and aws/ecs modules create."
  type        = list(string)
  nullable    = false
  default = [
    "arn:aws:iam::*:role/*-lambda-role",
    "arn:aws:iam::*:role/ecs-task-execution-*",
  ]

  validation {
    condition     = !contains(var.passable_role_arns, "*")
    error_message = "Name the roles. A wildcard lets the deploy bot run code with each role in the account."
  }
}
