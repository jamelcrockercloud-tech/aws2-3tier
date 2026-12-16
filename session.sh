# AWS-2 terminal setup. Run with:  source session.sh
# Sets up this terminal only. Stores no secrets; the password is typed in and never saved.

source ~/venvs/ansible/bin/activate
read -s -p "DB password (same one used for terraform apply): " TF_VAR_db_password; echo
export TF_VAR_db_password
export TF_VAR_my_ip_cidr="$(curl -s https://checkip.amazonaws.com)/32"
export PYTHONWARNINGS="ignore::DeprecationWarning"
echo "Ready. Your IP for the bastion rule: $TF_VAR_my_ip_cidr"
cd ~/aws2-3tier/terraform
