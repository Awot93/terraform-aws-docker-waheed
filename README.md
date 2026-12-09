# Automated Deployment of a Containerized Web Application on AWS Using Terraform

Terraform builds an EC2 instance and its security group on AWS. On first boot the instance installs Docker and starts an Nginx container that restarts by itself after a reboot. Terraform prints the application's public address when it finishes, and one command removes everything.

![Architecture](docs/architecture.png)

## What it does

| Requirement | How it is met |
|---|---|
| EC2 instance and security group | `main.tf`: one `t3.micro` (Amazon Linux 2023, 8 GB gp3) and the security group `lab-web-sg` |
| SSH restricted, app port open | SSH (22) allowed only from my IP (`ssh_cidr`, a /32). Port 80 open to the internet |
| Automated Docker install and app deploy | `user_data.sh.tftpl` runs on first boot: installs Docker, writes a small web page, starts the container |
| Restart after reboot | Docker is enabled at boot and the container uses `--restart unless-stopped` |
| Public address from Terraform | `outputs.tf`: `public_ip`, `app_url`, `health_url`, `instance_id` |
| Health check | Nginx serves `/health` and returns `ok` with HTTP 200 |

## Repository layout

```
versions.tf              Terraform and AWS provider versions
variables.tf             Region, instance type, SSH CIDR, key path, app port
main.tf                  AMI lookup, key pair, security group, EC2 instance
user_data.sh.tftpl       First-boot script (Docker install and app start)
outputs.tf               Public IP, app URL, health URL, instance ID
terraform.tfvars.example Template for your own settings
docs/architecture.png    Architecture diagram
evidence/                Command outputs and screenshots from my run
```

State files, `terraform.tfvars`, plans and keys are listed in `.gitignore` and are never committed.

## Prerequisites

- An AWS account and an IAM user with EC2 permissions (not the root user). Create an access key for it.
- Terraform 1.5 or newer, the AWS CLI and an SSH key pair.
- Credentials supplied only through environment variables:

```bash
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_DEFAULT_REGION="us-east-1"
```

Check them with `aws sts get-caller-identity`. It must show the IAM user, not root.

## Reproduce the setup

```bash
git clone https://github.com/Awot93/terraform-aws-docker-waheed.git
cd terraform-aws-docker-waheed

# 1. SSH key pair (only the .pub file is uploaded to AWS)
ssh-keygen -t ed25519 -f ~/.ssh/lab-key -N ""

# 2. Allow SSH from your own IP only
echo "ssh_cidr = \"$(curl -s https://ifconfig.me)/32\"" > terraform.tfvars

# 3. Build
terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Terraform prints the outputs when it finishes. Wait 2 to 3 minutes after `apply` for the first boot to install Docker and start the container.

## Test

**Deployment and HTTP health check**

```bash
curl -I "$(terraform output -raw app_url)"       # expect HTTP/1.1 200 OK
curl "$(terraform output -raw health_url)"       # expect: ok
```

Open `terraform output -raw app_url` in a browser to see the page.

**Reboot test**

```bash
aws ec2 reboot-instances --instance-ids "$(terraform output -raw instance_id)"
# poll the health URL until it answers 200 again (about a minute)
curl "$(terraform output -raw health_url)"

IP=$(terraform output -raw public_ip)
ssh -i ~/.ssh/lab-key ec2-user@$IP 'uptime -p; sudo docker ps'
```

After the reboot the uptime is back to a minute or two and the `web` container is `Up` for the same time, with nobody starting it.

## Results from my run

| Check | Result |
|---|---|
| `terraform apply` | 3 resources added (key pair, security group, instance) |
| HTTP health check | `200 OK`, `/health` returned `ok` |
| Before reboot | Server up 21 minutes, container up 20 minutes, restart policy `unless-stopped` |
| Reboot | One failed health check, then `200` again at the next sample |
| After reboot | Server up 2 minutes, container up 2 minutes, `200 OK`, `ok` |

Evidence is in `evidence/`:

- `01-terraform-apply.txt`: resources created and outputs
- `02-health-check.txt`: HTTP 200 and `ok`
- `03-app-browser.png`: the application in a browser
- `04-ec2-console.png`: the instance running in the AWS console
- `05-before-reboot.txt`, `06-reboot.txt`, `07-after-reboot.txt`: reboot test
- `08-app-after-reboot.png`: the application after the reboot
- `09-terraform-destroy.txt`: the resources removed
- `10-ec2-terminated.png`: the ec2 state after destrying it with terraform


## Security notes

- SSH is open only to one IP address. If your IP changes, update `terraform.tfvars` and run `terraform apply` again.
- The instance requires IMDSv2.
- Credentials come from environment variables. No key, secret or state file is in the repository.

## Problems I solved

- **`terraform apply` looked frozen at the `yes` prompt.** I had piped the command through `tee`, which stopped the prompt receiving my input. The apply had actually succeeded. I switched to `terraform plan -out=tfplan` followed by `terraform apply tfplan`.
- **AWS rejected my credentials with an "invalid header value" error.** A trailing newline had been saved with the keys. I stripped the whitespace from the environment variables and re-entered the secrets.
- **SSH timed out after my Codespace restarted.** My public IP had changed and the firewall only allowed the old one. I updated `ssh_cidr` and applied again.
- **`docker ps` over SSH was denied.** `ec2-user` is not in the `docker` group, so I used `sudo docker ps`.

## Remove everything

```bash
terraform destroy
```

Type `yes` when asked. This deletes the instance, the security group and the key pair, so nothing keeps running or costing credits. Afterwards, `terraform state list` shows nothing.

## Cost

One `t3.micro` with an 8 GB disk. I used an AWS Free plan account, so this ran on the sign-up credit. No Elastic IP, NAT gateway or load balancer is used.
