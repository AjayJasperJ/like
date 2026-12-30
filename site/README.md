# LIKE documentation site

The landing page is a small React/Vite application in `site/react/`. The technical
guides remain authored as Markdown and are rendered by `site/build.py`; this keeps
the content reviewable in Git and preserves guide routes, raw Markdown, search data
and the generated public API index.

## Local build

Requirements: Python 3.12+, Node 22+, and npm.

```sh
python -m pip install -r site/requirements.txt
python -m unittest discover -s site -p 'test_*.py'
python site/build.py --output /tmp/like-docs
npm ci --prefix site/react
npm run build --prefix site/react -- --outDir /tmp/like-react
mkdir -p /tmp/like-pages
cp -a /tmp/like-docs/. /tmp/like-pages/
cp /tmp/like-react/index.html /tmp/like-pages/index.html
mkdir -p /tmp/like-pages/assets
cp -a /tmp/like-react/assets/. /tmp/like-pages/assets/
python -m http.server 8000 --directory /tmp/like-pages
```

Open http://localhost:8000/like/. The React landing uses the project subpath
`/like/`, matching GitHub Pages. To preview the Markdown documentation by itself,
open a generated guide such as `/like/quickstart/`.

## Content and maintenance

- Edit guides in `site/content/`; register or remove routes in `site/pages.json`.
- Longer guides may live in `documents/`; update their source rather than creating a duplicate copy.
- Keep version, publication, platform-check and benchmark claims tied to current evidence.
- The Pages workflow builds and tests the Markdown documentation and React landing on pull requests. A push to `main` deploys the combined site through the GitHub Pages artifact workflow.
- The repository's Pages source must be set to **GitHub Actions** for deployment.

The landing has no analytics or runtime UI framework download. React is bundled during
the build; no CDN or secret is required.
