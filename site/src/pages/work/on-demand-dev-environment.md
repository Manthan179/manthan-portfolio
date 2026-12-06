---
layout: ../../layouts/Case.astro
title: A dev environment that exists only while someone uses it
summary: A hand-built AWS dev environment cost about $115 a month even when stopped and shared no code with production. I rebuilt it from the production templates so it can be switched off completely. Idle cost is now about $10–15 a month.
role: Designed and built it (72 of 76 commits on the infrastructure code), wrote the decision record and the tests.
stack: AWS CloudFormation (nested stacks), ECS Fargate, RDS PostgreSQL, ALB, VPC/NAT, Cognito, API Gateway WebSockets, Lambda, EventBridge Scheduler, SNS, GitHub Actions with OIDC, pytest
result:
  - "Idle cost **~$115 → ~$10–15 a month** (about 90 % less)"
  - "Rebuild from nothing: one button, **15–25 minutes**"
  - "Shuts down at 18:00 on its own; GitHub signs in with OIDC, so no AWS keys are stored"
when: September – October 2026
---

## The problem

The company's business platform (a multi-tenant SaaS on AWS) had a development environment that someone had built by hand in the AWS console. Three problems:

- **Cost:** about **$150 a month running and about $115 a month "stopped"**. Stopping the servers doesn't stop the NAT gateway, the load balancer and the public IPs, which bill around the clock.
- **Drift:** it shared no code with production, so "works in dev" proved little.
- **Nobody could rebuild it** if it broke.

## The decision

Dev runs **from the same templates as production** and **exists only while it's up**. I recorded this in an architecture decision record so the trade-offs are written down: bringing dev up takes time, and a database must survive being deleted.

## What I built

- **One CloudFormation master stack with 11 nested stacks:** network and NAT, security groups, load balancer, ECS service, RDS PostgreSQL, Cognito, API Gateway WebSockets and Lambdas, S3, and a bastion reachable through SSM only (no SSH port).
- **One switch:** an `EnvironmentState` parameter, up or down. Down deletes everything that bills by the hour.
- **The data survives:** every "down" takes a final database snapshot, and the next "up" restores from it.
- **One button:** a GitHub Actions workflow brings dev up or down. It authenticates to AWS with **OIDC**, so no AWS keys are stored in GitHub.
- **Guard rails:**
  - automatic shutdown at **18:00 Toronto time**, with a "keep it up tonight" switch
  - a **19:00 watchdog** (EventBridge Scheduler, Lambda, SNS) that emails if something is still running
  - a crash guard that cancels an ECS rollout stuck for 20 minutes instead of letting it retry forever
- **A change-set review gate:** before any update, the workflow shows what will *really* change. I added it after the first cycle reported 15 resources as "changing" when nothing actually changed. That noise trains people to stop reading change sets.
- **24 test files** (pytest) that check the templates before they reach AWS.

## Result

| | Before | After |
|---|---|---|
| Cost while idle | ~$115 / month | **~$10–15 / month** (storage, snapshots) |
| Cost while running | ~$150 / month | pay per hour it runs |
| Rebuild from nothing | not possible | one button, 15–25 minutes |
| Same code as production | no | yes |

The same templates then carried the first production release of the platform, with a written release runbook.

## What I'd point out in an interview

- **Idle cost** is where cloud money goes. NAT gateways and load balancers don't care that your servers are stopped.
- "Can we rebuild it from code?" is a reliability question, not just a tidiness one.
- Automation needs guard rails people can see: the 19:00 email exists because a forgotten environment is the most likely failure.
