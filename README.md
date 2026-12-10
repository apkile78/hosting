# CDDA WebAssembly Build

This repository contains the browser/WebAssembly build of Cataclysm: Dark Days Ahead.

## Offline browser ZIP (Windows)

The **Build offline browser ZIP** workflow assembles a self-contained ZIP with the game engine, data files, local copies of the UI dependencies, and a hidden local-server launcher.

- Run the workflow from **Actions → Build offline browser ZIP → Run workflow**, or let it run after a relevant push to `main`.
- Download the `CDDA-Offline-Windows` artifact from the successful workflow run.
- Extract it and double-click **Start Game.vbs**. The game opens in the default browser without a terminal or internet connection.
- Double-click **Stop Game.vbs** to stop the local server.

The launcher currently targets Windows. The local server binds only to 127.0.0.1; it is not public hosting. See [offline launcher notes](offline/README.md).

The regular hosted/PWA files remain available separately. Opening the raw `index.html` directly with `file://` is not a supported way to run this WebAssembly build.
