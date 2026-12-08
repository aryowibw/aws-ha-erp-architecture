terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}
provider "aws" { region = var.aws_region }

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"
  name    = "erp-ha-vpc"
  cidr    = "10.10.0.0/16"

  azs              = ["${var.aws_region}a", "${var.aws_region}b"]
  public_subnets   = ["10.10.1.0/24", "10.10.2.0/24"]
  private_subnets  = ["10.10.11.0/24", "10.10.12.0/24"]
  database_subnets = ["10.10.21.0/24", "10.10.22.0/24"]

  enable_nat_gateway     = true
  single_nat_gateway     = false
  one_nat_gateway_per_az = true
}

resource "aws_security_group" "alb_sg" {
  name   = "erp-alb-sg"
  vpc_id = module.vpc.vpc_id
  ingress { from_port = 80; to_port = 80; protocol = "tcp"; cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 443; to_port = 443; protocol = "tcp"; cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 0; to_port = 0; protocol = "-1"; cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_security_group" "app_sg" {
  name   = "erp-app-sg"
  vpc_id = module.vpc.vpc_id
  ingress { from_port = 8080; to_port = 8080; protocol = "tcp"; security_groups = [aws_security_group.alb_sg.id] }
  egress  { from_port = 0; to_port = 0; protocol = "-1"; cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_security_group" "db_sg" {
  name   = "erp-db-sg"
  vpc_id = module.vpc.vpc_id
  ingress { from_port = 3306; to_port = 3306; protocol = "tcp"; security_groups = [aws_security_group.app_sg.id] }
  ingress { from_port = 6379; to_port = 6379; protocol = "tcp"; security_groups = [aws_security_group.app_sg.id] }
}

resource "aws_lb" "erp_alb" {
  name               = "erp-ha-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = module.vpc.public_subnets
}

resource "aws_lb_target_group" "erp_tg" {
  name        = "erp-api-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = module.vpc.vpc_id
  target_type = "ip"
  health_check { path = "/health"; interval = 15 }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.erp_alb.arn
  port              = 80
  protocol          = "HTTP"
  default_action { type = "forward"; target_group_arn = aws_lb_target_group.erp_tg.arn }
}

resource "aws_route53_record" "erp_dns" {
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"
  alias { name = aws_lb.erp_alb.dns_name; zone_id = aws_lb.erp_alb.zone_id; evaluate_target_health = true }
}

resource "aws_db_subnet_group" "erp_db_subnet" {
  name       = "erp-db-subnet-group"
  subnet_ids = module.vpc.database_subnets
}

resource "aws_db_instance" "erp_mysql" {
  identifier                  = "erp-prod-mysql"
  engine                      = "mysql"
  engine_version              = "8.4"
  instance_class              = "db.t4g.medium"
  allocated_storage           = 50
  multi_az                    = true
  db_subnet_group_name        = aws_db_subnet_group.erp_db_subnet.name
  vpc_security_group_ids      = [aws_security_group.db_sg.id]
  username                    = "erp_admin"
  manage_master_user_password = true
  skip_final_snapshot         = true
}

resource "aws_s3_bucket" "erp_storage" { bucket_prefix = "enterprise-erp-assets-"; force_destroy = true }
resource "aws_sqs_queue" "erp_dlq" { name = "erp-jobs-dlq" }
resource "aws_sqs_queue" "erp_jobs" {
  name = "erp-async-jobs"
  redrive_policy = jsonencode({ deadLetterTargetArn = aws_sqs_queue.erp_dlq.arn, maxReceiveCount = 3 })
}
resource "aws_ecr_repository" "erp_repo" { name = "laravel-erp-app"; force_delete = true }
