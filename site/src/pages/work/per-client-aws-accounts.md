---
layout: ../../layouts/Case.astro
title: One AWS account per client, built and torn down from GitHub
summary: For a serverless registration product, each client gets its own AWS account. I wrote the infrastructure as code and the GitHub workflows that create and destroy the test environment and deploy to clients behind an approval gate.
role: Wrote all of the infrastructure code and CI/CD workflows for the product (49 of 49 commits on those paths).
stack: OpenTofu (Terraform language), AWS Organizations, Lambda (Node 22), API Gateway, DynamoDB, Cognito, SES, S3 + CloudFront, KMS, AWS Budgets, GitHub Actions
result:
  - "**One AWS account per client**, all from the same OpenTofu modules"
  - "Test environment built and destroyed by a workflow; client deploys need a recorded approval"
  - "A **$20 / month** budget alert on every account"
when: 2026
---

## Why one account per client

The product handles registrations (personal data) for several client organizations. Putting every client in one AWS account would make one mistake everyone's problem. A separate **child AWS account per client** gives:

- a hard security boundary: one client's data and permissions cannot reach another's
- a clear bill per client
- the option to hand an account over, or close it, without touching the others

## How it is built

The application is serverless: Node 22 Lambdas behind API Gateway, DynamoDB for data, Cognito for sign-in, SES for email, S3 and CloudFront for the web app, KMS for encryption.

Everything is written in **OpenTofu**, the open-source fork of Terraform that uses the same language. The same modules deploy to every account. A client differs only by its variables.

## The workflows

| Workflow | What it does |
|---|---|
| `uat-up` | Builds the whole test (UAT) environment from nothing |
| `uat-down` | Destroys it, so it costs nothing when nobody is testing |
| `client-deploy` | Deploys a release to one client's account, after a person approves it in GitHub |

The approval gate uses GitHub Environments. A release can't reach a client by accident, and the approval is recorded.

## Cost guard rails

Each account has an **AWS Budget of $20 a month**. It emails when actual spend passes 80 % or forecast spend passes 100 %. On a serverless product that should cost little, a budget alert is the cheapest early warning of a runaway loop or a misconfiguration.

## What I learned

- **Disposable environments change behaviour.** When UAT can be rebuilt in one run, people stop being afraid to test destructive scenarios on it.
- **Account boundaries beat IAM cleverness** for isolating clients. They're simpler to explain to a client's security team too.
- I also wrote infrastructure for the company website the same way: OpenTofu, S3 and CloudFront behind a WAF, a push to main deploys the test site, and production is deployed by hand.
