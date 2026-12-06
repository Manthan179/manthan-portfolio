export type Work = { slug: string; title: string; outcome: string; tags: string[]; metric: string; metricLabel: string; kind: string };

// Order = order on the home page. Keep outcomes to one plain sentence a recruiter can read.
export const work: Work[] = [
  {
    slug: "database-session-leak",
    metric: "15 → 0",
    metricLabel: "leaking database sessions, verified",
    kind: "Incident · CHUM",
    title: "Tracing a database session leak in a hospital system",
    outcome: "Fixed a leak of database sessions held open by live connections in a CHUM system: 15 leaking sessions down to 0, verified in production, with a connection pool sized to the database's real limit.",
    tags: ["PostgreSQL", "FastAPI", "Incident response", "RCA"],
  },
  {
    slug: "load-testing-a-clinical-system",
    metric: "0 errors",
    metricLabel: "at the 50-user target; limit measured near 100",
    kind: "Capacity · CHUM",
    title: "Will it hold 50 users? Load-testing a clinical system",
    outcome: "k6 load tests and PostgreSQL tuning before more teams joined: the 50-user target passed with 0 errors and inside its response-time goals, and the measured limit was about 100 users.",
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
    metricLabel: "k3s, Terraform, Ansible, Grafana",
    kind: "Kubernetes · This site",
    title: "This site: a Kubernetes lab you can break",
    outcome: "A Kubernetes lab for Oracle Cloud's free tier: Terraform, Ansible, k3s, Helm, an SLO with burn-rate alerts, a cost guard, and a button that deletes pods. It provisions itself when free capacity appears.",
    tags: ["Kubernetes", "GitOps", "Observability", "Terraform"],
  },
];
