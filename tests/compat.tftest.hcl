# Retrocompatibilidad: con una configuración que NO usa `tags` por entrada de subnet_config, el módulo crea los
# mismos recursos, con los mismos nombres físicos, claves de for_each y tags que en v1.0.4. Los valores esperados son
# literales calculados a partir del código de v1.0.4.
# Requiere Terraform >= 1.7 (mock_provider).

mock_provider "aws" {
  alias = "project"

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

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
    condition = alltrue([
      for k, sn in aws_subnet.subnet : length(sn.tags) == 2 && sn.tags["Team"] == "net"
    ])
    error_message = "Los tags de las subnets deben ser solo Name más additional_tags."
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

  assert {
    condition     = join(",", sort(keys(output.subnet_ids))) == "private-0,private-1,public-0" && join(",", sort(keys(output.route_table_ids))) == "private,public"
    error_message = "Los outputs cambiaron de claves."
  }
}
