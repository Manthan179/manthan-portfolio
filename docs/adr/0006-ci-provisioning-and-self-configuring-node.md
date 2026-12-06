# 0006: CI asks for capacity; the node configures itself (ansible-pull)

**Status:** accepted · **Date:** 2026-12-06

## Context
Always Free ARM capacity appears unpredictably. Retrying from a laptop only works while it's
awake. Configuring a new server over SSH from CI would mean opening SSH to the internet
(GitHub runners have changing IPs).

## Decision
- **`provision.yml` runs every 30 minutes** and applies Terraform with the ARM node enabled
  (4/24, then 2/12). "Out of host capacity" ends the run quietly; other errors fail it.
- It runs as **`lab-deployer`**, an OCI user that can manage only network, instances, volumes
  and the state bucket. Budgets, IAM and the cost guard live in a separate root
  (`lab/infra/account`) that only the account owner applies.
- **Terraform state** lives in a private, versioned Object Storage bucket shared by both roots.
- **The server configures itself on first boot:** cloud-init writes the secrets (root-only)
  and runs `ansible-pull` against this repo (`lab/ansible/local.yml`): hardening, k3s,
  secrets, Argo CD, root Application. SSH stays limited to the owner's IP.

## Consequences
- No laptop needed; nothing to SSH into from CI.
- Secrets are in the instance's user_data: readable by the account owner and by root on the
  VM, not by anyone else. A secrets manager (OCI Vault) would be the next step.
- `user_data` changes are ignored after creation so a rotated token can't rebuild the server;
  rotating secrets means updating the Kubernetes Secrets (Ansible) or recreating the node.
