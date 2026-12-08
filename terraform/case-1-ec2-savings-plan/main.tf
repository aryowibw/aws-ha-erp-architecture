variable "aws_region" { default = "ap-southeast-3" }
variable "private_subnets" { type = list(string) }
variable "app_sg_id" { type = string }
variable "alb_tg_arn" { type = string }
variable "ecr_repo_url" { type = string }
variable "db_secret_arn" { type = string }

provider "aws" { region = var.aws_region }

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_launch_template" "erp_ec2_lt" {
  name_prefix   = "erp-ec2-savings-plan-"
  image_id      = data.aws_ssm_parameter.al2023_ami.value
  instance_type = "m6i.large"

  network_interfaces {
    associate_public_ip_address = false
    security_groups             = [var.app_sg_id]
  }

  user_data = base64encode(<<-EOF
              #!/bin/bash
              dnf update -y && dnf install -y docker && systemctl enable --now docker
              docker run -d --restart always --name erp-api -p 8080:8080 -e DB_SECRET_ARN="${var.db_secret_arn}" ${var.ecr_repo_url}:latest api
              docker run -d --restart always --name erp-worker -e DB_SECRET_ARN="${var.db_secret_arn}" ${var.ecr_repo_url}:latest worker
              EOF
  )
}

resource "aws_autoscaling_group" "erp_asg" {
  name                = "erp-ec2-ha-asg"
  vpc_zone_identifier = var.private_subnets
  target_group_arns   = [var.alb_tg_arn]
  min_size            = 2
  max_size            = 6
  desired_capacity    = 2
  health_check_type   = "ELB"

  launch_template { id = aws_launch_template.erp_ec2_lt.id; version = "$Latest" }
}
