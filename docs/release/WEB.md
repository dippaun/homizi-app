# Web app and PWA

The Flutter web build is what Netlify publishes (`netlify.toml` publishes `build/web`). `web/_redirects` and the Netlify redirect send every path to `index.html`, so these routes stay stable:

| Path | Page |
| --- | --- |
| `/privacy` | Privacy Policy |
| `/terms` | Terms |
| `/support` | Support and safety |
| `/delete-account` | Account deletion instructions |

Each page shows the text **Draft, pending legal review**. They do not require a session. The session guard returns null for those paths, including while the app is still booting.

## Installable PWA

`web/manifest.json` sets `name` and `short_name` to HOMIZI, `display` to `standalone`, portrait orientation, and PNG icons at 192 and 512 for both `any` and `maskable`. `web/index.html` links the manifest and the Apple touch icon.

Flutter 3.44 generates `flutter_service_worker.js` as a cleanup worker: it unregisters itself and has no fetch listener, and the bootstrap comment says that worker is deprecated. Chrome will not treat that file as an installable service worker. After `flutter build web`, `tool/install_web_sw.py` copies `web/homizi_sw.js` over `flutter_service_worker.js`. The loader still registers that name. The replacement worker caches the app shell, handles `fetch` for same-origin GET requests, and calls `skipWaiting` so an open tab can see `controllerchange`.

Check a build with:

```bash
python3 tool/check_web_pwa.py build/web
```

## Update prompt

`web/index.html` keeps a banner, hidden until the deployed build differs from the one running. The running build id is the `?v=` that Flutter adds to the service worker name at build time. The deployed id is read from a fresh `flutter_bootstrap.js` (`serviceWorkerVersion`) on load, every 5 minutes, when the tab becomes visible again, and when a new worker takes over. A new worker alone never shows the banner, so a deploy that the page already loaded does not nag. The banner says "A new version of HOMIZI is available." Update refreshes the browser's copy of `index.html`, `flutter_bootstrap.js` and `main.dart.js`, clears the worker caches and reloads; Later hides it. Either choice is remembered in `localStorage` (`homizi-update-handled`) for that build id, so the banner does not come back for the same deploy. GitHub Pages lets the browser reuse index.html for 10 minutes, so a visit just after a deploy can still run the old build; the banner then shows, which is correct, and Update bypasses that cache.

Chrome's install criteria (HTTPS, manifest name, 192 and 512 icons, standalone display, and a service worker that handles fetch) are what that script checks. HTTPS is the Netlify site, not the local `file://` build.
