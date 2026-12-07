# Tags por entrada de subnet_config: se aplican solo a las subnets de ese grupo, se mezclan sobre
# `additional_tags` y, ante una colisión de clave, gana el tag del grupo. `Name` se rechaza.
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
  create_nat                 = false
  additional_tags            = { Team = "net", Tier = "global" }
}

run "tags_por_grupo" {
  command = apply

  providers = {
    aws.project = aws.project
  }

  variables {
    subnet_config = {
      public = {
        public        = true
        custom_routes = []
        tags          = { Tier = "public", "kubernetes.io/role/elb" = "1" }
        subnets       = [{ cidr_block = "10.0.0.0/24", availability_zone = "us-east-1a" }]
      }
      private = {
        public        = false
        custom_routes = []
        tags          = { Tier = "private" }
        subnets = [
          { cidr_block = "10.0.1.0/24", availability_zone = "us-east-1a" },
          { cidr_block = "10.0.2.0/24", availability_zone = "us-east-1b" },
        ]
      }
      data = {
        public        = false
        custom_routes = []
        subnets       = [{ cidr_block = "10.0.3.0/24", availability_zone = "us-east-1a" }]
      }
    }
  }

  # Los tags del grupo se aplican a todas las subnets del grupo y pisan additional_tags
  assert {
    condition     = aws_subnet.subnet["public-0"].tags["Tier"] == "public" && aws_subnet.subnet["public-0"].tags["kubernetes.io/role/elb"] == "1"
    error_message = "Los tags del grupo public no se aplicaron."
  }

  assert {
    condition     = aws_subnet.subnet["private-0"].tags["Tier"] == "private" && aws_subnet.subnet["private-1"].tags["Tier"] == "private"
    error_message = "Los tags del grupo private deben aplicarse a todas sus subnets."
  }

  # Se conservan Name y additional_tags
  assert {
    condition     = aws_subnet.subnet["private-1"].tags["Name"] == "acme-demo-dev-subnet-private-2" && aws_subnet.subnet["private-1"].tags["Team"] == "net"
    error_message = "Name y additional_tags deben conservarse."
  }

  # Un grupo sin tags no recibe los de otro grupo y conserva additional_tags tal cual
  assert {
    condition     = aws_subnet.subnet["data-0"].tags["Tier"] == "global" && length(aws_subnet.subnet["data-0"].tags) == 3 && !contains(keys(aws_subnet.subnet["data-0"].tags), "kubernetes.io/role/elb")
    error_message = "Un grupo sin tags no debe cambiar."
  }

  # Los tags de un grupo no llegan a otros recursos
  assert {
    condition     = aws_route_table.route_table["public"].tags["Tier"] == "global" && aws_vpc.vpc.tags["Tier"] == "global"
    error_message = "Los tags por subnet solo aplican a las subnets."
  }
}

run "rechaza_name_en_tags_del_grupo" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    subnet_config = {
      private = {
        public        = false
        custom_routes = []
        tags          = { Name = "custom-name" }
        subnets       = [{ cidr_block = "10.0.1.0/24", availability_zone = "us-east-1a" }]
      }
    }
  }

  expect_failures = [var.subnet_config]
}

run "rechaza_name_en_minuscula_en_tags_del_grupo" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    subnet_config = {
      private = {
        public        = false
        custom_routes = []
        tags          = { name = "custom-name" }
        subnets       = [{ cidr_block = "10.0.1.0/24", availability_zone = "us-east-1a" }]
      }
    }
  }

  expect_failures = [var.subnet_config]
}
