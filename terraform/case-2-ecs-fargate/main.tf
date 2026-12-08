variable "aws_region" { default = "ap-southeast-3" }
variable "private_subnets" { type = list(string) }
variable "app_sg_id" { type = string }
variable "alb_tg_arn" { type = string }
variable "ecr_repo_url" { type = string }
variable "db_secret_arn" { type = string }
variable "ecs_execution_role_arn" { type = string }

provider "aws" { region = var.aws_region }

resource "aws_ecs_cluster" "erp_fargate" {
  name = "erp-ha-fargate-cluster"
  setting { name = "containerInsights"; value = "enabled" }
}

resource "aws_ecs_task_definition" "erp_api_task" {
  family                   = "erp-laravel-api"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "1024"
  memory                   = "2048"
  execution_role_arn       = var.ecs_execution_role_arn

  container_definitions = jsonencode([{
    name = "erp-api", image = "${var.ecr_repo_url}:latest", command = ["api"], essential = true,
    portMappings = [{ containerPort = 8080, protocol = "tcp" }],
    secrets = [{ name = "DB_SECRET", valueFrom = var.db_secret_arn }]
  }])
}

resource "aws_ecs_task_definition" "erp_worker_task" {
  family                   = "erp-laravel-worker"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "512"
  memory                   = "1024"
  execution_role_arn       = var.ecs_execution_role_arn

  container_definitions = jsonencode([{
    name = "erp-worker", image = "${var.ecr_repo_url}:latest", command = ["worker"], essential = true,
    secrets = [{ name = "DB_SECRET", valueFrom = var.db_secret_arn }]
  }])
}

resource "aws_ecs_service" "erp_api_service" {
  name            = "erp-api-service"
  cluster         = aws_ecs_cluster.erp_fargate.id
  task_definition = aws_ecs_task_definition.erp_api_task.arn
  desired_count   = 2
  launch_type     = "FARGATE"
  network_configuration { subnets = var.private_subnets; security_groups = [var.app_sg_id]; assign_public_ip = false }
  load_balancer { target_group_arn = var.alb_tg_arn; container_name = "erp-api"; container_port = 8080 }
}

resource "aws_ecs_service" "erp_worker_service" {
  name            = "erp-worker-service"
  cluster         = aws_ecs_cluster.erp_fargate.id
  task_definition = aws_ecs_task_definition.erp_worker_task.arn
  desired_count   = 2
  launch_type     = "FARGATE"
  network_configuration { subnets = var.private_subnets; security_groups = [var.app_sg_id]; assign_public_ip = false }
}
