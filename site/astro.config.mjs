import { defineConfig } from "astro/config";

// On a custom domain the site lives at "/". Before that, GitHub Pages serves it
// under /<repo>/; CI sets SITE_URL and SITE_BASE accordingly (see site.yml).
export default defineConfig({
  site: process.env.SITE_URL || "https://manthanprajapati.dev",
  base: process.env.SITE_BASE || "/",
  trailingSlash: "always",
});
