# Estado ANTERIOR a que el flow log tuviera `count` (módulo <= 1.0.4): los recursos en sus direcciones SIN índice.
# Solo para tests: copia fiel de los recursos del flow log de upstream v1.0.4 (main.tf y locals.tf).
# El test aplica esta fixture con el provider mockeado y después planifica el módulo real con el mismo state_key:
# si falta un bloque `moved`, el objeto se planifica como creación y su id/ARN deja de ser conocido.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

variable "client" { type = string }
variable "project" { type = string }
variable "environment" { type = string }
variable "cidr_block" { type = string }
variable "flow_log_retention_in_days" { type = number }

locals {
  base_name                 = "${var.client}-${var.project}-${var.environment}"
  vpc_name                  = "${local.base_name}-vpc"
  flow_logs_name            = "${local.base_name}-flow-logs"
  vpc_flow_log_name         = "${local.base_name}-vpc-flow-log"
  vpc_flow_logs_role_name   = "${local.base_name}-vpc-flow-logs-role"
  vpc_flow_logs_policy_name = "${local.base_name}-vpc-flow-logs-policy"
}

resource "aws_vpc" "vpc" {
  cidr_block           = var.cidr_block
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = local.vpc_name }
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name = local.vpc_flow_logs_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = { Name = local.vpc_flow_logs_role_name }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name = local.vpc_flow_logs_policy_name

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ],
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_role_policy_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

resource "aws_cloudwatch_log_group" "vpc_flow_log_group" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.vpc.id}"
  retention_in_days = var.flow_log_retention_in_days
  tags              = { Name = local.flow_logs_name }
}

resource "aws_flow_log" "vpc_flow_log" {
  vpc_id               = aws_vpc.vpc.id
  log_destination      = aws_cloudwatch_log_group.vpc_flow_log_group.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn

  tags = { Name = local.vpc_flow_log_name }
}

output "vpc_id" { value = aws_vpc.vpc.id }
output "role_arn" { value = aws_iam_role.vpc_flow_logs_role.arn }
output "role_id" { value = aws_iam_role.vpc_flow_logs_role.id }
output "policy_arn" { value = aws_iam_policy.vpc_flow_logs_policy.arn }
output "attachment_id" { value = aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment.id }
output "log_group_arn" { value = aws_cloudwatch_log_group.vpc_flow_log_group.arn }
output "log_group_name" { value = aws_cloudwatch_log_group.vpc_flow_log_group.name }
output "flow_log_id" { value = aws_flow_log.vpc_flow_log.id }
