# nouri.cyclebyte.dev

The Nouri website: plain HTML and CSS, no JavaScript, no build step, no cookies or analytics.

- Pages: `index.html`, `about/`, `privacy/`, `terms/`, `support/`, `404.html`. The header, footer and the SVG shape sprite are repeated in each page, so a change to them goes in every file.
- Styles: `assets/site.css`. Colors, shapes and type follow `docs/DESIGN.md`. The display face is Bricolage Grotesque (SIL OFL 1.1, `assets/OFL.txt`), subset to Latin as WOFF2.
- Screenshots in `assets/shots/` come from the CI "screenshots" artifact (simulator UI tests), resized to 600 px WebP.
- `privacy/` and `terms/` must match `docs/PRIVACY.md` and `docs/DISCLAIMER.md` word for word. Update both together.
- The App Store button is a "Coming soon" label. When the listing is live, turn both `<span class="btn dark store">` elements in `index.html` into links, and add `<meta name="apple-itunes-app" content="app-id=…">` to the head.
- `staticwebapp.config.json` sets the 404 page, security headers (a strict content security policy with no scripts) and caching.

Deploys from `main` by `.github/workflows/website.yml` whenever `website/` changes.
