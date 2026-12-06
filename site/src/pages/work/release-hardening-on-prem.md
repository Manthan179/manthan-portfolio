---
layout: ../../layouts/Case.astro
title: Safer releases on locked-down hospital servers
summary: The CHUM system ships through GitLab CI and Ansible onto on-premises servers with no internet-facing cloud. I hardened that pipeline with image scanning, pinned base images, a reliable rollback and no secrets in logs.
role: Hardened an existing pipeline that teammates had originally built, and added release checks. I support the production releases.
stack: GitLab CI, Ansible, Docker, Harbor registry, HashiCorp Vault, Alembic migrations, Nginx, API gateway, single sign-on, Trivy
result:
  - "**4 production releases** between late August and October 2026"
  - "The first carried **58 backend and 118 frontend commits**"
  - "Image scanning, a digest-pinned base image, a reliable rollback and no secrets in deploy logs"
when: 2025 – 2026
---

## The environment

Hospital systems don't run in a public cloud. Each environment of the CHUM oncology system is one application server and one database server inside the hospital network:

- **Nginx** for TLS, an **API gateway**, and the **FastAPI** backend in Docker
- **single sign-on** for staff
- **Harbor** as the private image registry and **HashiCorp Vault** for secrets
- **GitLab CI** and **Ansible** for delivery

Releases have to be safe because there is little room for downtime. Moving an image between environments means saving it to a file, copying it, loading it and pushing it into that environment's own registry.

## The pipeline (built by the team)

GitLab CI runs three stages: **build**, **tag-previous** and **deploy**. The deploy job runs an Ansible playbook that reads secrets from Vault, runs the database migrations (`alembic upgrade head`) and then starts the new container. Rollback re-deploys the image tagged `:previous`. The frontend has its own Ansible playbooks that back up the current build before replacing it.

## What I changed

- **Reliable rollback:** made the job that tags the previous image consistent with the deploy, so rolling back always finds the right image. Rollback is the one path you can't test during an incident, so it gets tested now.
- **No secrets in logs:** made sure secrets are never written to deploy logs.
- **Pinned base image:** moved to a slim Python 3.12 image **pinned by digest**, not by tag. Builds are reproducible, and a base image can't change underneath a release.
- **Binary-only dependency installs:** no compiling packages from source on the build server, which is faster and has fewer surprises.
- **Image scanning:** a Trivy scan script that reports HIGH and CRITICAL vulnerabilities before an image is promoted.
- **Release check:** a script that compares what is about to ship with what production actually runs, so release notes match reality.
- Earlier work on these servers: storage mounts and making services come back cleanly after a reboot.

## Results

Four production deliveries between late August and October 2026, the first carrying 58 backend and 118 frontend commits, with written delivery and test records for the hospital.

## Why it matters

Most DevOps material assumes Kubernetes in the cloud. Plenty of important systems run on a couple of VMs behind a hospital firewall, where you can't add a managed service. Making releases safe there means the basics done carefully: reproducible images, scanned dependencies, secrets that stay secret, and a rollback you trust.
