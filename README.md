# 🏢 Enterprise High-Availability ERP Infrastructure on AWS

![Terraform](https://img.shields.io/badge/IaC-Terraform-623CE4?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/Cloud-AWS_Multi_AZ-FF9900?logo=amazonaws&logoColor=white)
![Docker](https://img.shields.io/badge/Container-Docker-2496ED?logo=docker&logoColor=white)
![Security](https://img.shields.io/badge/Security-Trivy-1904DA?logo=aquasecurity&logoColor=white)
![Laravel](https://img.shields.io/badge/Target_App-Laravel_13-FF2D20?logo=laravel&logoColor=white)

A production-grade, Multi-AZ **High-Availability (HA) AWS Infrastructure & FinOps Reference Architecture** built with **Terraform** for a containerized **Laravel 13 ERP System (API & Asynchronous Queue Workers)**.

This repository contrasts two distinct AWS compute strategies over a shared resilient foundation (**VPC Multi-AZ, Route 53, WAF, CloudFront, ALB, RDS MySQL Multi-AZ, ElastiCache Redis, S3, and SQS**):
* **Case 1:** **Amazon EC2 + Auto Scaling Group** optimized with **1-Year Compute Savings Plans / Reserved Instances** for steady 24/7 enterprise workloads.
* **Case 2:** **Amazon ECS Fargate** for serverless container orchestration, zero OS maintenance, and rapid burst scaling.

---

## 🏗 Architecture Diagrams

### Case 1: Amazon EC2 + Auto Scaling Group (Savings Plans / RI)
![Case 1 Architecture](docs/images/case-1-ec2-architecture.png)

### Case 2: Amazon ECS Fargate (Serverless Containers)
![Case 2 Architecture](docs/images/case-2-fargate-architecture.png)

---

## ⚖️ FinOps & Engineering Trade-Off Analysis

| Evaluation Criteria | Case 1: EC2 + Auto Scaling (Savings Plans / RI) | Case 2: AWS ECS Fargate (Serverless) |
| :--- | :--- | :--- |
| **Cost Optimization (FinOps)** | **Best for Steady 24/7 Traffic.** Committing to 1-Year Compute Savings Plans reduces compute cost by **35%–42%** compared to On-Demand. | **Best for Bursty / Scheduled Workers.** Billed per second; background workers (payroll, PDF invoicing) scale to `0` (`$0` idle cost). |
| **Auto-Scaling Speed** | Moderate (**2–4 minutes**) due to EC2 instance boot and container initialization time. | Near-Instant (**15–30 seconds**) as tasks launch directly onto AWS-managed serverless capacity. |
| **Operational Overhead** | Requires AMI patching, Docker daemon updates, and host disk/memory monitoring. | **Zero OS Maintenance.** DevOps team focuses strictly on container images, IAM, and networking. |
| **Security Isolation** | Multiple containers (API & Worker) share the same Linux host kernel. | **Dedicated Micro-VM Kernel Isolation** per ECS Task by default. |

---

## 📂 Repository Structure

```text
aws-ha-erp-architecture/
├── .github/workflows/ci-cd.yml     # Terraform validation & Trivy container security scan
├── docker/                         # Multi-stage PHP 8.4 Alpine + Nginx + SQS Worker entrypoint
├── terraform/
│   ├── shared-foundation/          # VPC Multi-AZ, Route 53, ALB, RDS Multi-AZ, S3, SQS, ECR
│   ├── case-1-ec2-savings-plan/    # Launch Template & EC2 Auto Scaling Group
│   └── case-2-ecs-fargate/         # ECS Cluster, Fargate API & Worker Services
├── docs/images/                    # Architecture diagrams (Case 1 & Case 2)
└── README.md
```
