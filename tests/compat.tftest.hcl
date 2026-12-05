# Retrocompatibilidad: con una configuración que NO usa `create_flow_log`, el módulo crea los mismos recursos, con los
# mismos nombres físicos, claves de for_each y atributos que en v1.0.4. Los valores esperados son literales
# calculados a partir del código de v1.0.4. Las direcciones (con `[0]`) y su migración desde las anteriores
# se prueban en migration_flow_log.tftest.hcl.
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
  additional_tags            = { Team = "net" }

  subnet_config = {
    public = {
      public        = true
      custom_routes = []
      subnets       = [{ cidr_block = "10.0.0.0/24", availability_zone = "us-east-1a" }]
    }
    private = {
      public        = false
      include_nat   = true
      custom_routes = []
      subnets = [
        { cidr_block = "10.0.1.0/24", availability_zone = "us-east-1a" },
        { cidr_block = "10.0.2.0/24", availability_zone = "us-east-1b" },
      ]
    }
  }
}

run "recursos_y_nombres_sin_cambios" {
  command = apply

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_vpc.vpc.tags["Name"] == "acme-demo-dev-vpc" && aws_vpc.vpc.cidr_block == "10.0.0.0/16"
    error_message = "Nombre o CIDR de la VPC cambiaron."
  }

  assert {
    condition     = join(",", sort(keys(aws_subnet.subnet))) == "private-0,private-1,public-0"
    error_message = "Las claves de for_each de las subnets cambiaron."
  }

  assert {
    condition     = aws_subnet.subnet["private-1"].tags["Name"] == "acme-demo-dev-subnet-private-2" && aws_subnet.subnet["public-0"].tags["Name"] == "acme-demo-dev-subnet-public-1"
    error_message = "Los nombres de las subnets cambiaron."
  }

  assert {
    condition     = join(",", sort(keys(aws_route_table.route_table))) == "private,public" && aws_route_table.route_table["private"].tags["Name"] == "acme-demo-dev-rtb-private"
    error_message = "Las route tables cambiaron."
  }

  assert {
    condition     = aws_internet_gateway.igw[0].tags["Name"] == "acme-demo-dev-igw" && aws_nat_gateway.nat_zonal["nat-0"].tags["Name"] == "acme-demo-dev-nat" && aws_eip.eip[0].tags["Name"] == "acme-demo-dev-eip"
    error_message = "IGW, NAT o EIP cambiaron."
  }

  assert {
    condition     = aws_default_security_group.default.tags["Name"] == "default"
    error_message = "El default security group cambió."
  }

  # Flow log: los cinco recursos existen, uno de cada tipo, con los nombres y atributos de v1.0.4
  assert {
    condition     = length(aws_iam_role.vpc_flow_logs_role) == 1 && aws_iam_role.vpc_flow_logs_role[0].name == "acme-demo-dev-vpc-flow-logs-role" && aws_iam_role.vpc_flow_logs_role[0].tags["Name"] == "acme-demo-dev-vpc-flow-logs-role" && aws_iam_role.vpc_flow_logs_role[0].tags["Team"] == "net"
    error_message = "El rol IAM del flow log cambió."
  }

  assert {
    condition     = jsondecode(aws_iam_role.vpc_flow_logs_role[0].assume_role_policy).Statement[0].Principal.Service == "vpc-flow-logs.amazonaws.com"
    error_message = "La trust policy del rol cambió."
  }

  assert {
    condition     = length(aws_iam_policy.vpc_flow_logs_policy) == 1 && aws_iam_policy.vpc_flow_logs_policy[0].name == "acme-demo-dev-vpc-flow-logs-policy" && jsondecode(aws_iam_policy.vpc_flow_logs_policy[0].policy).Statement[0].Resource == "*" && join(",", jsondecode(aws_iam_policy.vpc_flow_logs_policy[0].policy).Statement[0].Action) == "logs:CreateLogGroup,logs:CreateLogStream,logs:PutLogEvents"
    error_message = "La policy del flow log cambió."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment) == 1 && aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment[0].role == "acme-demo-dev-vpc-flow-logs-role"
    error_message = "El attachment del flow log cambió."
  }

  assert {
    condition     = length(aws_cloudwatch_log_group.vpc_flow_log_group) == 1 && aws_cloudwatch_log_group.vpc_flow_log_group[0].name == "/aws/vpc/flow-logs/${aws_vpc.vpc.id}" && aws_cloudwatch_log_group.vpc_flow_log_group[0].retention_in_days == 30 && aws_cloudwatch_log_group.vpc_flow_log_group[0].tags["Name"] == "acme-demo-dev-flow-logs"
    error_message = "El log group del flow log cambió."
  }

  assert {
    condition     = aws_cloudwatch_log_group.vpc_flow_log_group[0].kms_key_id == null
    error_message = "Sin flow_log_kms_key_id el log group debe seguir sin KMS (como en v1.0.4)."
  }

  assert {
    condition = (
      length(aws_flow_log.vpc_flow_log) == 1 &&
      aws_flow_log.vpc_flow_log[0].vpc_id == aws_vpc.vpc.id &&
      aws_flow_log.vpc_flow_log[0].log_destination == "arn:aws:logs:us-east-1:123456789012:log-group:mock-log-group" &&
      aws_flow_log.vpc_flow_log[0].log_destination_type == "cloud-watch-logs" &&
      aws_flow_log.vpc_flow_log[0].traffic_type == "ALL" &&
      aws_flow_log.vpc_flow_log[0].iam_role_arn == "arn:aws:iam::123456789012:role/mock-role" &&
      aws_flow_log.vpc_flow_log[0].tags["Name"] == "acme-demo-dev-vpc-flow-log"
    )
    error_message = "El flow log cambió (destino, rol, tipo de tráfico o nombre)."
  }

  assert {
    condition     = join(",", sort(keys(output.subnet_ids))) == "private-0,private-1,public-0" && join(",", sort(keys(output.route_table_ids))) == "private,public"
    error_message = "Los outputs cambiaron de claves."
  }
}
