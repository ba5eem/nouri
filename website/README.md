# nouri.cyclebyte.dev

The Nouri website: plain HTML and CSS, no JavaScript, no cookies or analytics.

## Editing

The pages are generated. Edit the sources in `tools/website/`, then run:

```
python3 tools/website/build.py
```

- `build.py`: page shells (head, nav, footer) and the About, Privacy, Terms, Support, Accessibility and 404 pages.
- `built.py`: the How it was built page. Its figures were measured on December 11, 2026.
- `home-main.html`: the homepage body.
- `base.css` and `extra.css`: combined into `assets/site.css`.
- `symbols.svg`: the food shapes and Pip (from `shapes.py`, following `docs/DESIGN.md`). `icons.svg`: the Apple and GitHub marks.

Privacy and Terms must match `docs/PRIVACY.md` and `docs/DISCLAIMER.md` word for word. The build stops if the notice no longer matches.

## Assets

Every file in `assets/` except the font license has a fingerprint of its contents in its name, for example `light-01-today.673d6265.webp`. They're cached for a year, and a changed file gets a new name, so visitors always see the latest version.

To replace a screenshot, put the new image in `assets/shots/` under its plain name (for example `light-01-today.webp`), delete the old fingerprinted copy, and run the build. Screenshots come from the CI "screenshots" artifact, resized to 600 px WebP.

## App Store

The App Store button is a "Coming soon" label. When the listing is live, turn both `<span class="btn dark store">` elements in `tools/website/home-main.html` into links, add `<meta name="apple-itunes-app" content="app-id=…">` to the head in `build.py`, and rebuild.

## Deploying

`.github/workflows/website.yml` deploys `website/` from `main` whenever it changes. `staticwebapp.config.json` (written by the build) sets the 404 page, the security headers and the caching.
