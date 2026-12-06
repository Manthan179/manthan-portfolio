export type Work = { slug: string; title: string; outcome: string; tags: string[]; metric: string; metricLabel: string; kind: string };

// Order = order on the home page. Keep outcomes to one plain sentence a recruiter can read.
export const work: Work[] = [
  {
    slug: "hospital-outage-connection-leak",
    metric: "0 stuck sessions",
    metricLabel: "after the fix, down from 15 leaking",
    kind: "Incident · CHUM",
    title: "A hospital system went down. I traced it to a connection leak.",
    outcome: "Production outage at CHUM: every request failed. Root cause was database sessions held open by live connections. Fixed and verified with zero stuck sessions.",
    tags: ["PostgreSQL", "FastAPI", "Incident response", "RCA"],
  },
  {
    slug: "load-testing-a-clinical-system",
    metric: "p95 1.31 s",
    metricLabel: "at 50 users, 0 errors",
    kind: "Capacity · CHUM",
    title: "Will it hold 50 users? Load-testing a clinical system",
    outcome: "k6 load test and PostgreSQL tuning before go-live: 50 users at p95 1.3 s with 0 errors, and a measured limit of about 100 users.",
    tags: ["k6", "PostgreSQL tuning", "Capacity planning", "Linux"],
  },
  {
    slug: "on-demand-dev-environment",
    metric: "~90% less",
    metricLabel: "idle cost: $115 → $10–15 a month",
    kind: "AWS · FinOps",
    title: "A dev environment that exists only while someone uses it",
    outcome: "Rebuilt a hand-made AWS dev environment as code. Idle cost went from about $115 to $10–15 a month, with one button to bring it up.",
    tags: ["AWS", "CloudFormation", "GitHub Actions OIDC", "FinOps"],
  },
  {
    slug: "per-client-aws-accounts",
    metric: "1 account / client",
    metricLabel: "created and destroyed from GitHub",
    kind: "AWS · IaC",
    title: "One AWS account per client, built and torn down from GitHub",
    outcome: "Serverless product where each client gets its own AWS account. UAT is created and destroyed by a workflow, and client deploys go through an approval gate.",
    tags: ["OpenTofu / Terraform", "AWS Organizations", "Lambda", "Budgets"],
  },
  {
    slug: "release-hardening-on-prem",
    metric: "4 releases",
    metricLabel: "to the hospital in 2 months",
    kind: "CI/CD · On-prem",
    title: "Safer releases on locked-down hospital servers",
    outcome: "On-premises GitLab CI and Ansible pipeline: added image scanning, pinned base images, fixed rollback and stopped secrets leaking into logs.",
    tags: ["GitLab CI", "Ansible", "Trivy", "Vault", "Docker"],
  },
  {
    slug: "this-site",
    metric: "$0 / month",
    metricLabel: "k3s, GitOps, Prometheus, live",
    kind: "Kubernetes · This site",
    title: "This site: a Kubernetes lab you can break",
    outcome: "Terraform, Ansible, k3s, Argo CD, Prometheus, Grafana and Loki on one free cloud server, with an SLO, alerts and a button that deletes pods.",
    tags: ["Kubernetes", "GitOps", "Observability", "Terraform"],
  },
];
