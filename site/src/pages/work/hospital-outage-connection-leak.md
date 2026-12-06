---
layout: ../../layouts/Case.astro
title: A hospital system went down. I traced it to a connection leak.
summary: Every request to a clinical oncology system at CHUM started failing. The cause was database sessions held open by WebSocket and streaming connections. I led the diagnosis and the fix, and verified it in production.
role: Led the production diagnosis, the root-cause analysis and the fix (with the development team, using AI-assisted code review). Wrote the incident record.
stack: PostgreSQL 15, FastAPI, SQLAlchemy, WebSockets / Server-Sent Events, Docker, on-premises Linux servers
when: July 2026
---

## The situation

The system tracks cancer patients through their exams and treatments at CHUM (Centre hospitalier de l'Université de Montréal). Care teams use it all day. Downtime means nurses and doctors stop working from it.

One morning, every page returned **Internal Server Error**. The database log showed why: PostgreSQL had hit its connection limit (`max_connections = 100`) and was refusing new clients with *too many clients already*.

## Restarting was not the fix

A restart brought connections down from 85 to 14 and the system came back. But that only resets the counter. I watched the count afterwards: it climbed again at roughly **one connection per hour**, with only a few dozen users. A leak, not a load problem. A restart would have bought a few days.

## Diagnosis on production, read-only

Production is a hospital server, so every check I ran was read-only. I took a snapshot of `pg_stat_activity`:

- **82 of 97** usable connections were in use, with about **30 users** online.
- **15 sessions** were `idle in transaction`, the oldest for **5 h 10 min**, leaking about 3 per hour.
- All 15 had last run **the same query**: the per-request lookup of the logged-in user.

```sql
SELECT state, count(*), max(now() - state_change) AS oldest
FROM pg_stat_activity
WHERE datname = current_database()
GROUP BY state;
```

"Idle in transaction" plus the same query every time pointed at code that opened a transaction and never closed it.

## Root cause

The real-time endpoints (a WebSocket for live updates and a Server-Sent Events stream for comments) received a database session through the framework's dependency injection. They used it once, to look up the user, and then **kept it for the whole life of the connection**. A user who left a tab open all day held a database connection all day.

Two more problems made it worse:

- The connection pool was configured for 60 + 90 = **150** connections against a database ceiling of **97**. The application could ask for more than the database could give.
- SQL echo was on in production. Logs rotated every 7–8 minutes, so only **about 40 minutes** of history existed. An earlier incident a user had reported could never be investigated because the logs were gone.

## The fix

- The user lookup on long-lived connections moved to a short session that is closed right away.
- The pool was resized to 50 + 50, below the database limit.
- SQL echo was turned off outside development, so logs now cover days instead of minutes.
- A 30-second user cache cut the repeated lookups, with immediate eviction when a user's roles change, so removing a permission still takes effect at once.

A second review pass found a second leaking endpoint (the comment stream) that the first pass had missed. It was fixed in the same batch of changes.

## Verified, not assumed

- With sockets deliberately held open, **0 sessions** sat idle in transaction.
- Removing a permission took effect in about **1.3 seconds**.
- A later load test held 100 WebSockets open with **0** leaked sessions. That test is the [next case study](/work/load-testing-a-clinical-system/).

## What I took from it

- A restart that "fixes" an outage is a clue, not a fix. Measure what grows back.
- Check the configuration against the real limits: a pool bigger than the database is a timed outage.
- Logs you cannot keep are logs you do not have. Retention is part of incident readiness.
- An earlier static audit had already flagged the WebSocket session handling as critical. Findings need an owner and a date, or they wait for the outage.
