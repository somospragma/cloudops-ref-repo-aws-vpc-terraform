# Migración sin recreación: el state de un consumidor de v1.0.4 tiene los cinco recursos del flow log SIN índice
# (aws_flow_log.vpc_flow_log, ...). En esta versión tienen `count`; los bloques `moved` de moved.tf deben mover cada
# objeto a `<recurso>[0]` en lugar de destruirlo y crearlo de nuevo.
#
# `estado_previo` aplica la fixture con las direcciones VIEJAS (copia fiel del código de v1.0.4); `conserva_objetos`
# planifica el módulo con el mismo state_key y compara ids/ARN: si falta un `moved` o apunta mal, el objeto se
# planifica como creación, su valor queda "known after apply" y la comparación falla.
# ALCANCE: el provider mockeado NO marca reemplazos por atributos ForceNew; esto prueba los `moved` y los nombres
# literales, no el plan real contra AWS.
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
  client                     = "acme"
  project                    = "demo"
  environment                = "dev"
  aws_region                 = "us-east-1"
  cidr_block                 = "10.0.0.0/16"
  flow_log_retention_in_days = 30
  subnet_config              = {}
  create_igw                 = false
  create_nat                 = false
}

run "estado_previo" {
  state_key = "migracion_flow_log"

  providers = {
    aws = aws.project
  }

  module {
    source = "./tests/fixtures/pre_flow_log"
  }
}

run "conserva_objetos" {
  state_key = "migracion_flow_log"
  command   = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_vpc.vpc.id == run.estado_previo.vpc_id
    error_message = "La VPC se recrearía."
  }

  assert {
    condition     = aws_iam_role.vpc_flow_logs_role[0].id == run.estado_previo.role_id && aws_iam_role.vpc_flow_logs_role[0].arn == run.estado_previo.role_arn
    error_message = "El rol IAM del flow log se recrearía: falta o está mal el moved."
  }

  assert {
    condition     = aws_iam_policy.vpc_flow_logs_policy[0].arn == run.estado_previo.policy_arn
    error_message = "La policy del flow log se recrearía: falta o está mal el moved."
  }

  assert {
    condition     = aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment[0].id == run.estado_previo.attachment_id
    error_message = "El attachment del flow log se recrearía: falta o está mal el moved."
  }

  assert {
    condition     = aws_cloudwatch_log_group.vpc_flow_log_group[0].arn == run.estado_previo.log_group_arn
    error_message = "El log group del flow log se recrearía (se perderían los logs): falta o está mal el moved."
  }

  assert {
    condition     = aws_flow_log.vpc_flow_log[0].id == run.estado_previo.flow_log_id
    error_message = "El flow log se recrearía: falta o está mal el moved."
  }

  # Literales: el mock no detecta ForceNew, así que los nombres físicos se fijan por texto.
  assert {
    condition     = aws_iam_role.vpc_flow_logs_role[0].name == "acme-demo-dev-vpc-flow-logs-role" && aws_iam_policy.vpc_flow_logs_policy[0].name == "acme-demo-dev-vpc-flow-logs-policy" && aws_cloudwatch_log_group.vpc_flow_log_group[0].name == run.estado_previo.log_group_name
    error_message = "Un nombre físico del flow log cambió respecto del state previo."
  }
}
