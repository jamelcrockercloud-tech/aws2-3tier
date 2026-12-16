# AWS-2: 3-Tier Web App on AWS (Terraform + OpenTofu + Ansible)

A public **Application Load Balancer** in front of an **EC2 Auto Scaling Group** (2 Availability Zones, private subnets), backed by a private **RDS MySQL** database. Built with **Terraform**, verified with **OpenTofu**, configured with **Ansible**.

![Architecture diagram](docs/architecture.png)

## What it does

1. A user opens the ALB's web address (HTTP :80).
2. The ALB forwards the request to one of two EC2 web servers in private subnets (one per AZ).
3. The web server checks the RDS MySQL database (:3306) and serves a page saying **"Connected to DB: yes"** and which server answered.

## Stack

| Layer | Service | Notes |
| --- | --- | --- |
| Network | VPC 10.0.0.0/16 via `terraform-aws-modules/vpc/aws` | 2 public, 2 private app, 2 private DB subnets across 2 AZs; IGW; single NAT Gateway |
| Load balancing | Application Load Balancer | Listener :80 → target group, health check `GET /` |
| Compute | Launch template + Auto Scaling Group | Ubuntu 24.04, t3.micro, IMDSv2, min 2 / desired 2 / max 4, tag `Role=web` |
| Database | RDS MySQL 8.4 (db.t3.micro) | Private DB subnets, `publicly_accessible = false` |
| Admin access | Bastion host | SSH only from my IP; Ansible connects through it |
| Provisioning | Terraform (verified with OpenTofu) | 36 resources |
| Configuration | Ansible | `amazon.aws.aws_ec2` dynamic inventory, nginx, DB check, templated page |

## Design decisions

### Community VPC module instead of a hand-built VPC
One module block creates the VPC, six subnets across two AZs, the Internet Gateway, the NAT Gateway, route tables and the DB subnet group. It's the pattern real teams use, and it avoids routing mistakes. **Trade-off:** one NAT Gateway to save cost; production would use one per AZ.

### Security group chaining
| Security group | Allows in | From |
| --- | --- | --- |
| `alb-sg` | 80, 443 | 0.0.0.0/0 |
| `web-sg` | 80 | `alb-sg` |
| `web-sg` | 22 | `bastion-sg` |
| `db-sg` | 3306 | `web-sg` |
| `bastion-sg` | 22 | my IP /32 |

Rules reference **security groups, not IP ranges**, so access follows the instances automatically when the Auto Scaling Group replaces them. Only the ALB faces the internet. The database accepts connections only from the web tier.

### Ansible dynamic inventory instead of a static hosts file
Auto Scaling replaces instances, and their IPs change. The `aws_ec2` inventory plugin asks AWS at runtime for running instances tagged `Project=aws2-3tier` and `Role=web`, so the inventory is never out of date.

### Ansible instead of `user_data`
`user_data` runs once at boot and isn't safe to re-run. The playbook is declarative and idempotent: the second run reports `changed=0`. Terraform does **provisioning** and Ansible does **configuration**, a clean separation of concerns.

### Terraform and OpenTofu
The same HCL ran unchanged through `tofu init / validate / plan` and produced the same 36-resource plan. HCL is the skill; the tool is interchangeable.

## Verification

| # | Screenshot | What it proves |
| --- | --- | --- |
| 1 | ![](docs/screenshots/01-terraform-plan.png) | `terraform plan`: **36 to add, 0 to change, 0 to destroy**, plus the 5 outputs |
| 2 | ![](docs/screenshots/02-security-group-chain.png) | `web-sg` allows port 80 and 22 **only from other security groups** (`cidr_blocks = []`) |
| 3 | ![](docs/screenshots/03-opentofu-plan.png) | OpenTofu plans the **same 36 resources** from the same code |
| 4 | ![](docs/screenshots/04-ansible-play-recap.png) | Ansible on both servers: `unreachable=0 failed=0`, and **`changed=0`** on re-run (idempotent) |
| 5 | ![](docs/screenshots/05-app-in-browser.png) | The app through the ALB: **Connected to DB: yes** |
| 6 | ![](docs/screenshots/06-alb-load-balancing-healthy.png) | The ALB alternates between both servers (two AZs); both targets **healthy** |

## How to run it

```bash
# One terminal session setup (prompts for the DB password, sets your IP,
# and moves you into the terraform folder)
source session.sh

# Build
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# Configure
cd ../ansible
BASTION_IP=$(terraform -chdir=../terraform output -raw bastion_public_ip)
DB_HOST=$(terraform -chdir=../terraform output -raw db_address)
DB_USER=$(terraform -chdir=../terraform output -raw db_username)
cat > group_vars/all.yml <<EOF
ansible_ssh_common_args: >-
  -o ProxyCommand="ssh -W %h:%p -q -i ~/.ssh/aws2-key -o StrictHostKeyChecking=no ubuntu@${BASTION_IP}"
db_host: ${DB_HOST}
db_user: ${DB_USER}
db_name: appdb
EOF
ansible-inventory --graph
ansible role_web -m ping
ansible-playbook playbook.yml

# Verify
terraform -chdir=../terraform output -raw alb_url

# Tear down (stops all charges)
cd ../terraform
terraform destroy
```

## Problems I hit and fixed

Real errors from building this, with cause and fix, are in **[docs/lessons-learned.md](docs/lessons-learned.md)**: duplicate Terraform blocks, an IAM 403, the Auto Scaling service-linked role, a missing Ansible inventory, and SSH timeouts after my home IP changed.

## Known trade-offs and next steps

- **ASG health check type is EC2, not ELB**, because instances are configured by Ansible after launch. Next: bake a golden AMI with Packer using this playbook, then switch to ELB health checks.
- **New instances need an Ansible run.** A golden AMI, or triggering Ansible on scale-out, would close that gap.
- **HTTPS:** add an ACM certificate and a 443 listener with an HTTP-to-HTTPS redirect.
- **Admin access:** replace the IP-locked bastion with AWS Systems Manager Session Manager (no open port 22).
- **Secrets:** move the DB password to AWS Secrets Manager or Ansible Vault.
- **State:** remote state in S3 with locking, and a CI pipeline running `terraform plan` on pull requests.
- **Resilience:** RDS Multi-AZ and one NAT Gateway per AZ.

## Cost note

The NAT Gateway, ALB, EC2 instances and RDS bill by the hour. The stack was built, verified and destroyed with `terraform destroy`.

## Repository layout

```
.
├── README.md
├── session.sh                 # per-terminal setup (no secrets stored)
├── docs/
│   ├── architecture.png
│   ├── lessons-learned.md
│   └── screenshots/
├── terraform/
│   ├── versions.tf  variables.tf  terraform.tfvars
│   ├── network.tf   security.tf   compute.tf
│   └── database.tf  outputs.tf
└── ansible/
    ├── ansible.cfg
    ├── inventory/aws_ec2.yml
    ├── playbook.yml
    └── templates/index.html.j2
```
