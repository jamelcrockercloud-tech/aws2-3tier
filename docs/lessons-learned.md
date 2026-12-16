# Lessons learned: real errors from building AWS-2

Every error below happened while building this project. Each entry has what I saw, why it happened, how I fixed it, and the habit that prevents it.

## 1. Duplicate module / data / locals

**Saw:** `Duplicate module call "vpc"`, `Duplicate data "aws_availability_zones"`, `Duplicate local value "azs"` in `security.tf`.
**Why:** While copying the security group code, I also copied the end of the network code and a heading line into `security.tf`. Terraform reads every `.tf` file in the folder as one configuration, so each name must exist only once.
**Fix:** Rewrote `security.tf` with only the security group blocks.
**Habit:** Copy only the code itself, never headings. Run `head -2 *.tf` to check every file starts correctly, and run `terraform validate` after each new file.

## 2. Stray `}` on line 1

**Saw:** `Argument or block definition required ... line 1: }`
**Why:** I deleted lines with `sed` twice. The second run removed real code and left a closing brace with no opening.
**Fix:** Replaced the whole file in one paste with a here-doc (`cat > file <<'EOF' ... EOF`).
**Habit:** Back up first (`cp file file.bak`), preview with `sed -n '1,33p' file`, and only then delete with `sed -i '1,33d' file`.

## 3. Duplicate output definition

**Saw:** `An output named "alb_url" was already defined at output.tf:1`, raised in `outputs.tf`.
**Why:** Two files existed, `output.tf` and `outputs.tf`, from a misspelled `nano` command. `nano` silently creates any file name you type.
**Fix:** Compared them with `diff`, kept the complete one, and deleted the other.
**Habit:** Run `ls *.tf` before `init` and expect exactly 7 `.tf` files plus `terraform.tfvars`. Use Tab to complete file names.

## 4. Terraform asked for `var.db_password` / `var.my_ip_cidr`

**Saw:** `var.db_password ... Enter a value:`. Once, I typed `yes` into a `var.my_ip_cidr` prompt and got `"yes" is not a valid CIDR block`.
**Why:** `TF_VAR_*` environment variables last only for one terminal session. Terraform needs every variable, even for `destroy`.
**Fix:** Pressed Ctrl+C, exported the variables, and re-ran.
**Habit:** Start every terminal with `source session.sh`. Read the line above `Enter a value:`: `var.x` means a variable is missing; only `Do you really want to...` wants `yes`.

## 5. IAM 403: not authorized to perform `ec2:DescribeImages`

**Saw:** `StatusCode: 403 ... UnauthorizedOperation ... no identity-based policy allows`.
**Why:** The IAM user existed and its keys worked, but no permissions policy was attached.
**Fix:** Attached `AdministratorAccess` to the lab user in the IAM console (as root or another admin).
**Habit:** After creating a user, test one real call such as `aws ec2 describe-availability-zones`. 403 means "I know who you are, but you're not allowed"; 401 means "I don't know who you are". In production, use least privilege instead of AdministratorAccess.

## 6. Auto Scaling service-linked role: access denied

**Saw:** `Access denied when attempting to assume role ... AWSServiceRoleForAutoScaling`, partway through `apply`.
**Why:** It was the first Auto Scaling Group in a new account. AWS creates the service-linked role on first use, and IAM changes take a moment to take effect.
**Fix:** Confirmed the role existed, waited, re-ran `terraform plan -out=tfplan` and `terraform apply tfplan`. Only the failed ASG was rebuilt.
**Habit:** In a new account, create service-linked roles up front. A failed apply is safe to resume because the state file remembers what was built. A saved plan goes stale after a partial apply, so always re-plan.

## 7. Ansible: playbook, inventory and template not found

**Saw:** `playbook.yml could not be found`; `No inventory was parsed, only implicit localhost`; `Could not find or access 'templates/index.html.j2'`.
**Why:** Files were missing or misnamed. With no inventory, Ansible quietly does nothing; it shows purple warnings, not red errors.
**Fix:** Created each file in one paste with a here-doc.
**Habit:** Before any Ansible run: `find . -type f | sort` should list exactly 5 files. Then `ansible-inventory --graph` must show `@role_web` with 2 IPs before anything else.

## 8. SSH timeout through the bastion

**Saw:** `UNREACHABLE! ... Connection timed out during banner exchange ... UNKNOWN port 65535`.
**Why:** My home IP changed overnight. The bastion security group only allowed the old IP, so the first hop never got an answer.
**Fix:** Re-exported `TF_VAR_my_ip_cidr` and ran plan and apply (a 1-to-change plan on the bastion security group). Tested each hop by hand with `ssh`.
**Habit:** "Timed out" points to a firewall or wrong address; "Permission denied" points to the key. Test multi-hop connections one leg at a time. Better long-term fix: SSM Session Manager.

## 9. A port test that lied

**Saw:** `nc -zv <rds-endpoint> 3306` reported `succeeded` from my laptop, even though RDS has only a private IP.
**Why:** My laptop can't route to a private VPC address, so something on my own computer or network answered instead (WSL networking, security software, or the home router).
**Fix:** Proved the security posture with the AWS API instead: `PubliclyAccessible = False`, and `db-sg` allows 3306 only from `web-sg`.
**Habit:** Verify security settings at the source (the AWS configuration), not only with network probes from a network you don't control.
