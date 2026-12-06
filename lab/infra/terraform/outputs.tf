output "node_public_ips" {
  description = "k3s server first, then the agent."
  value       = oci_core_instance.node[*].public_ip
}

output "node_private_ips" {
  value = oci_core_instance.node[*].private_ip
}

output "tunnel_token" {
  description = "Feed to Ansible (it becomes a Kubernetes Secret). Never commit it."
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.lab.token
  sensitive   = true
}

output "api_url" {
  value = "https://api.${var.domain}"
}

output "public_dashboard_note" {
  value = "The public dashboard lives on Grafana Cloud (see site/src/lib/links.ts)."
}
