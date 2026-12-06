// After `astro build`: when the site is served under a sub-path (SITE_BASE, e.g.
// "/manthan-portfolio/"), prefix root-relative links in the HTML so they keep working.
// Does nothing when SITE_BASE is "/" (custom domain).
import fs from "node:fs";
import path from "node:path";

const base = (process.env.SITE_BASE || "/").replace(/\/?$/, "/");
if (base === "/") process.exit(0);
let files = 0, links = 0;
function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (p.endsWith(".html")) {
      const html = fs.readFileSync(p, "utf8");
      const out = html.replace(/\b(href|src|poster)="\/(?!\/)([^"]*)"/g, (m, attr, rest) => {
        if (("/" + rest).startsWith(base)) return m; // Astro already prefixed it
        links++;
        return `${attr}="${base}${rest}"`;
      });
      if (out !== html) { fs.writeFileSync(p, out); files++; }
    }
  }
}
walk("dist");
console.log(`rebase: ${links} links in ${files} files now start with ${base}`);
