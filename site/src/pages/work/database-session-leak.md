---
layout: ../../layouts/Case.astro
title: Tracing a database session leak in a hospital system
summary: A clinical oncology system at CHUM was slowly running out of database connections. I traced it to sessions held open by WebSocket and streaming connections, led the fix, and verified it in production. Leaking sessions went from 15 to 0.
role: Led the diagnosis, the root-cause analysis and the fix with the development team (using AI-assisted code review), and wrote the incident record.
stack: PostgreSQL 15, FastAPI, SQLAlchemy, WebSockets / Server-Sent Events, Docker, on-premises Linux servers
result:
  - "**15 → 0** sessions left idle in transaction, verified in production"
  - "Connection pool resized to 50 + 50, below the database's limit of 97"
  - "Removing a permission takes effect in about **1.3 s**, even with the new user cache"
when: July 2026
---

## Context

The system tracks cancer patients through their exams and treatments at CHUM (Centre hospitalier de l'Université de Montréal). It's used by 50+ nurses, managers and administrative staff across four environments (dev, UAT, pre-prod, prod), all day, so reliability matters more than features.

In July 2026, PostgreSQL reached its connection limit and the application started failing to open connections. Restarting freed the connections, but that was the start of the investigation, not the end.

## A restart is a clue, not a fix

After the restart, I watched the connection count. It climbed back at about **one connection per hour**, with only a few dozen users online. That pattern means a leak, not load. Left alone, the same problem would come back within days.

## Diagnosis, read-only

All checks on production were read-only queries against PostgreSQL's activity view:

```sql
SELECT state, count(*), max(now() - state_change) AS oldest
FROM pg_stat_activity
WHERE datname = current_database()
GROUP BY state;
```

What it showed:

- **82 of 97** usable connections were in use with about **30 users** online.
- **15 sessions** were `idle in transaction`, the oldest for **5 h 10 min**, growing by about 3 per hour.
- All 15 had last run **the same query**: the lookup of the logged-in user.

"Idle in transaction" and the same query every time point to code that opens a transaction and never closes it.

## Root cause

The real-time endpoints (a WebSocket for live updates and a Server-Sent Events stream for comments) received a database session through the framework's dependency injection. They used it once, to look up the user, and then **kept it for the life of the connection**. A browser tab left open all day held a database connection all day.

Two configuration issues made it worse:

- The connection pool allowed up to **150** connections against a database ceiling of **97**, so the application could ask for more than the database could give.
- SQL statement logging was on in production, so logs rotated after about **40 minutes**. That's too short to investigate anything reported later in the day.

## The fix

- Long-lived connections now look up the user with a short session that is closed right away.
- The pool was resized to 50 + 50, below the database limit.
- SQL statement logging was turned off outside development, so logs now cover days instead of minutes.
- A 30-second user cache cut repeated lookups, and it's evicted immediately when a user's roles change, so removing a permission still takes effect at once.

A second review pass found the same pattern in the comment stream, which the first pass had missed. It was fixed in the same batch of changes.

## Verified, not assumed

- With connections deliberately held open, **0 sessions** sat idle in transaction (down from 15).
- Removing a permission took effect in about **1.3 seconds**.
- A later load test held 100 WebSockets open with **0** leaked sessions. That test is the [next case study](/work/load-testing-a-clinical-system/).

## What I took from it

- Measure what grows back after a restart.
- Check configuration against real limits: a pool bigger than the database is a future incident.
- Log retention is part of incident readiness.
