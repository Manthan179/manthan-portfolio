data "cloudflare_zone" "site" {
  filter = { name = var.domain }
}

resource "random_bytes" "tunnel_secret" {
  length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "lab" {
  account_id    = var.cloudflare_account_id
  name          = "k3s-lab"
  config_src    = "cloudflare"
  tunnel_secret = random_bytes.tunnel_secret.base64
}

# Which public hostname goes to which in-cluster Service.
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "lab" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.lab.id
  config = {
    ingress = [
      {
        hostname = "api.${var.domain}"
        service  = "http://pulse.pulse.svc.cluster.local:80"
      },
      {
        hostname = "grafana.${var.domain}"
        service  = "http://kube-prometheus-stack-grafana.monitoring.svc.cluster.local:80"
      },
      { service = "http_status:404" },
    ]
  }
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "lab" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.lab.id
}

resource "cloudflare_dns_record" "tunnel" {
  for_each = toset(["api", "grafana"])
  zone_id  = data.cloudflare_zone.site.zone_id
  name     = "${each.key}.${var.domain}"
  type     = "CNAME"
  content  = "${cloudflare_zero_trust_tunnel_cloudflared.lab.id}.cfargotunnel.com"
  proxied  = true
  ttl      = 1
}

# The static site is served by GitHub Pages (DNS only, so GitHub can issue its certificate).
resource "cloudflare_dns_record" "pages_apex" {
  for_each = toset(["185.199.108.153", "185.199.109.153", "185.199.110.153", "185.199.111.153"])
  zone_id  = data.cloudflare_zone.site.zone_id
  name     = var.domain
  type     = "A"
  content  = each.value
  proxied  = false
  ttl      = 3600
}

resource "cloudflare_dns_record" "pages_www" {
  zone_id = data.cloudflare_zone.site.zone_id
  name    = "www.${var.domain}"
  type    = "CNAME"
  content = var.github_pages_host
  proxied = false
  ttl     = 3600
}

# Edge rate limit on the chaos button (the free plan allows one rule):
# a visitor can press it a few times, a script cannot hammer it.
resource "cloudflare_ruleset" "rate_limit" {
  zone_id = data.cloudflare_zone.site.zone_id
  name    = "rate-limit-chaos"
  kind    = "zone"
  phase   = "http_ratelimit"
  rules = [{
    description = "Limit Kill a pod presses per visitor"
    expression  = "(http.host eq \"api.${var.domain}\" and http.request.uri.path eq \"/api/chaos/kill-pod\")"
    action      = "block"
    ratelimit = {
      characteristics     = ["ip.src", "cf.colo.id"]
      period              = 10
      requests_per_period = 3
      mitigation_timeout  = 10
    }
  }]
}
