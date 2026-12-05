# create_flow_log: con `false` no se crean el flow log ni sus cuatro recursos asociados.
# Requiere Terraform >= 1.7 (mock_provider).

mock_provider "aws" {
  alias = "project"

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/mock-policy"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:mock-log-group"
    }
  }
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"
  aws_region  = "us-east-1"
  cidr_block  = "10.0.0.0/16"
  create_igw  = false
  create_nat  = false

  subnet_config = {
    private = {
      public        = false
      custom_routes = []
      subnets       = [{ cidr_block = "10.0.1.0/24", availability_zone = "us-east-1a" }]
    }
  }
}

run "sin_flow_log" {
  command = apply

  providers = {
    aws.project = aws.project
  }

  variables {
    create_flow_log = false
  }

  assert {
    condition = (
      length(aws_flow_log.vpc_flow_log) == 0 &&
      length(aws_iam_role.vpc_flow_logs_role) == 0 &&
      length(aws_iam_policy.vpc_flow_logs_policy) == 0 &&
      length(aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment) == 0 &&
      length(aws_cloudwatch_log_group.vpc_flow_log_group) == 0
    )
    error_message = "Con create_flow_log = false no debe crearse ningún recurso del flow log."
  }

  assert {
    condition     = aws_vpc.vpc.tags["Name"] == "acme-demo-dev-vpc" && length(aws_subnet.subnet) == 1
    error_message = "El resto de la red debe crearse igual."
  }
}

run "con_flow_log_por_defecto" {
  command = apply

  providers = {
    aws.project = aws.project
  }

  variables {
    flow_log_retention_in_days = 365
  }

  assert {
    condition = (
      length(aws_flow_log.vpc_flow_log) == 1 &&
      length(aws_iam_role.vpc_flow_logs_role) == 1 &&
      length(aws_iam_policy.vpc_flow_logs_policy) == 1 &&
      length(aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment) == 1 &&
      length(aws_cloudwatch_log_group.vpc_flow_log_group) == 1 &&
      aws_cloudwatch_log_group.vpc_flow_log_group[0].retention_in_days == 365
    )
    error_message = "Por defecto deben crearse los cinco recursos del flow log, con la retención indicada."
  }
}

run "retencion_cero_se_conserva" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    flow_log_retention_in_days = 0
  }

  assert {
    condition     = aws_cloudwatch_log_group.vpc_flow_log_group[0].retention_in_days == 0
    error_message = "retention_in_days = 0 (retención infinita) debe llegar al log group."
  }
}

run "null_en_create_flow_log_equivale_al_default" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    create_flow_log            = null
    flow_log_retention_in_days = 30
  }

  assert {
    condition     = length(aws_flow_log.vpc_flow_log) == 1
    error_message = "create_flow_log = null debe comportarse como el default (true)."
  }
}

run "rechaza_retencion_con_flow_log_desactivado" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    create_flow_log            = false
    flow_log_retention_in_days = 30
  }

  expect_failures = [aws_default_security_group.default]
}

run "rechaza_crear_el_log_group_sin_retencion" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  expect_failures = [aws_cloudwatch_log_group.vpc_flow_log_group]
}
