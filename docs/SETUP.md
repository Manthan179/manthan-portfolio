# Deploying the lab from scratch

About an hour the first time. Everything except the account sign-ups is code.

## 0. Accounts (once, by hand)
- **Oracle Cloud** free tier. Home region: Canada Southeast (Montreal), `ca-montreal-1`.
- **Cloudflare** free plan, with the domain added as a zone.
- **GitHub** repository with Pages enabled (Settings → Pages → Source: GitHub Actions).

## 1. Local keys (never committed)
```bash
ssh-keygen -t ed25519 -f ~/.ssh/portfolio_lab -C portfolio-lab      # server SSH key
```
**Oracle API key:** Console → your profile → *API keys* → *Add API key* → *Generate API key pair*. Save the private key as `~/.oci/oci_api_key.pem` (`chmod 600`). The console shows a config snippet with the tenancy OCID, user OCID and fingerprint.

**Cloudflare API token:** My Profile → API Tokens → Create custom token with these permissions:
- *Account · Cloudflare Tunnel · Edit*
- *Zone · Zone · Read*
- *Zone · DNS · Edit*
- *Zone · Zone WAF · Edit*

Limit the token to your zone and account.
```bash
export CLOUDFLARE_API_TOKEN=...          # in your shell only
```

**Gmail app password** for alert emails: Google Account → Security → 2-Step Verification → App passwords.

## 2. Terraform state bucket
Oracle Console → Storage → Buckets → create `tf-state-portfolio` (private). Note the Object Storage namespace shown on the bucket page.

## 3. Infrastructure
```bash
cd lab/infra/terraform
cp terraform.tfvars.example terraform.tfvars        # fill in; admin_cidr = "$(curl -s ifconfig.me)/32"
cp backend.hcl.example backend.hcl                  # fill in namespace
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan                          # read it
terraform apply tfplan
terraform output server_public_ip
```
If Oracle reports *Out of host capacity* for the ARM shape, retry later or switch `availability_domains[0]` to another domain. This is common on the free tier.

## 4. Server
```bash
cd ../../ansible
ansible-galaxy collection install -r requirements.yml
cp inventory.ini.example inventory.ini              # put the IP in
cp group_vars/lab/vault.yml.example group_vars/lab/vault.yml
#   vault_cloudflared_token: terraform -chdir=../infra/terraform output -raw tunnel_token
ansible-vault encrypt group_vars/lab/vault.yml
ansible-playbook site.yml --ask-vault-pass
```
Ansible hardens the server, installs k3s, creates the secrets, installs Argo CD and applies the root Application. From then on Argo CD deploys everything in `lab/gitops/apps`. It takes about 5–10 minutes for Prometheus, Loki and Grafana to settle.

## 5. Check
```bash
ssh -i ~/.ssh/portfolio_lab ubuntu@<ip> sudo k3s kubectl get applications -n argocd
curl https://api.<domain>/api/status
```
Admin access to Grafana or Argo CD goes over SSH port forwarding. Neither has a public login.
```bash
ssh -i ~/.ssh/portfolio_lab -L 6443:127.0.0.1:6443 ubuntu@<ip>      # then use the k3s kubeconfig locally
kubectl -n argocd port-forward svc/argo-cd-argocd-server 8081:80
```

## Tearing down
`terraform destroy` removes the server, network, tunnel and DNS records. The state bucket stays.
