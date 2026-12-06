# 0003: GitOps with Argo CD; a deploy is a git commit

**Status:** accepted · **Date:** 2026-12-06

## Context
CI could deploy with `kubectl` or `helm upgrade`, but then CI needs cluster credentials, and the cluster's real state can drift from git.

## Decision
**Argo CD** runs in the cluster and syncs from this repository (app of apps in `lab/gitops`). The release workflow builds and scans the image, then **commits the new tag** to `lab/chart/pulse/values.yaml`. Argo CD rolls it out. `selfHeal` reverts manual changes made to the cluster.

## Consequences
- CI holds **no cluster credentials**; the cluster pulls.
- Every deploy is a reviewable commit; rollback is `git revert`.
- Bot commits land on `main` (marked `[skip ci]`). With branch protection this needs a bypass for the bot, or a switch to Argo CD Image Updater / Renovate (listed as a next step).
- The bootstrap (installing Argo CD itself) is done once by Ansible through the k3s Helm controller.
