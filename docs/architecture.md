Architecture
```mermaid
flowchart LR
user((Internet users))-->|HTTP 80| alb
you((You))-->|SSH 22 from your IP only| bastion
subgraph vpc["VPC 10.0.0.0/16"]
subgraph pub["Public subnets: AZ-a,AZ-b"]
alb[Application Load Balancer]
nat[NATGateway]
bastion[Bastion host]
end
subgraph app["Private app subnets:AZ-a,AZ-b"]
asg["EC2 Auto Scaling Group<br/>min 2 / desired 2/ max4"]
end
subgraph db["Private DB subnets: AZ-a,AZ-b"]
rds[(RDS MySQL)]
end
end
alb-->|80, ALB SG only| asg
bastion-->|22, bation SG only| asg
asg-->|3306, web SG only| asg
asg-->|apt updayes| nat
style vpc stroke-daesharray: 5.5
```
