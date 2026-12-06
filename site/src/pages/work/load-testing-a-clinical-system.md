---
layout: ../../layouts/Case.astro
title: "Will it hold 50 users? Load-testing a clinical system"
summary: Before more care teams joined, I load-tested the CHUM oncology system and tuned its PostgreSQL server. Result at the 50-user target was p95 1.31 s with 0 errors, and a measured limit of about 100 users.
role: Led the scalability review, the server tuning runbook and the k6 load tests on pre-production.
stack: k6, PostgreSQL 15, Linux (LVM, rsync), VMware snapshots, FastAPI
result:
  - "50-user target passed: worklist p95 **1.31 s**, **0 errors**"
  - "Limit measured near **100 users**; the bottleneck was the single app worker, not the database"
  - "100 held WebSockets left **0** leaked sessions"
when: May – August 2026
---

## The question

The system was used by about 25–30 people at once. The plan was to open it to more teams, with a target of **50 concurrent users**. Nobody knew whether it would hold, and finding out in production at a hospital was not an option.

## Step 1: a scalability review

I documented a review of the codebase and the servers: **38 code findings** (13 frontend, 25 backend) and **3 infrastructure findings**, each with a priority and a plan.

On the servers, the review found room to improve:

- **Size PostgreSQL's memory settings to the machine**, starting with `shared_buffers`.
- **Add query statistics** (`pg_stat_statements`) to see which queries cost the most.
- **Give the database room to grow** by using the larger data disk.
- Two small tables (one of them 35 rows) had been read by full table scan about **6.6 million times** each: a cheap indexing win.

## Step 2: tune the server, carefully

I wrote a step-by-step runbook and ran it on pre-production first. Ordering mattered:

1. **VMware snapshot first**, so every step could be undone.
2. Raise `max_connections` (to 300) *before* deploying code that opens more connections.
3. Memory settings sized to the machine (`shared_buffers`, `effective_cache_size`), plus `work_mem` 16 MB and `random_page_cost` 1.1.
4. Enable `pg_stat_statements` to see real query cost.
5. Grow the root volume with LVM.
6. Move stored documents to the data disk with `rsync` and check the copy with `diff -r` before switching.

The production version of the runbook was written as an execution sheet with a check after each step. It recommended *deferring* the riskiest move (relocating the database data folder) to its own window.

## Step 3: load test with k6

Two scenarios ran at the same time: users browsing the main screens, and **100 WebSockets** held open (the connection type behind the session leak in the [previous case study](/work/database-session-leak/)). Pass criteria were set before the run: worklist p95 under 2 s, dashboard p95 under 2.5 s.

| Real users | Worklist median | Worklist p95 | Dashboard p95 | Errors |
|---|---|---|---|---|
| **50 (target)** | 0.48 s | **1.31 s** | 0.61 s | 0 |
| 70 | 0.58 s | 2.12 s | 1.35 s | 0 |
| 100 | 2.4 s | 9.81 s | 6.78 s | 0 |

Database queries stayed around **1 ms**. The 100 held WebSockets left **0** sessions idle in transaction. The bottleneck was the single application worker, not the database. One worker covers the target with margin and tops out near 100 users, so adding workers was not needed yet. That was useful to know before buying anything.

## The part I'm most careful to tell: my first runs were wrong

The first runs gave false results, and I only found out by questioning numbers that looked too good or too bad:

- **The script read the login token from the wrong JSON path.** Requests were failing authentication fast, which looked like great latency.
- **The token expired mid-run** (about a 5-minute lifetime). Later minutes of a long test measured error pages.
- **Think time was unrealistic.** With 2–6 s pauses, 50 virtual users behaved like about **1,000 real users**. Real clinical users pause 20–40 s between actions. Fixing that changed the conclusion from "fails" to "passes with margin".

Load tests lie quietly. Now I check the response bodies and not just the status codes, and I model think time on how people really work.
