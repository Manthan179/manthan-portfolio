# 0004: The static site lives outside the cluster

**Status:** accepted · **Date:** 2026-12-06

## Context
The audience is recruiters who give a site 30 seconds. If the portfolio itself ran in the lab, any lab outage would turn the first impression into an error page.

## Decision
The site is built with Astro and served by **GitHub Pages**. Only the Live panel calls the lab API, from the browser. If the API doesn't answer, the panel says so plainly and links to how the lab is built.

## Consequences
- The first impression never depends on a single free VM.
- The site needs CORS on the API (limited to the site's origin) and must handle every API state: loading, live, recovering, offline.
