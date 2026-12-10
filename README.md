# CDDA WebAssembly Build

This repository contains the browser/WebAssembly build of Cataclysm: Dark Days Ahead.

The root **index.html** is the browser entry page. It embeds the actual game page (**game.html**) in the same browser view. Game assets and WebAssembly remain alongside those files.

## Offline browser ZIP (Windows)

The **Build offline browser ZIP** workflow assembles a self-contained ZIP with the game engine, data files, local copies of the UI dependencies, and a hidden local-server launcher.

- Run the workflow from **Actions → Build offline browser ZIP → Run workflow**, or let it run after a relevant push to `main`.
- Download the `CDDA-Offline-Windows` artifact from the successful workflow run.
- Extract it and double-click **Start Game.vbs**. It opens the root `index.html` launcher, which embeds `game.html` in the page.
- Double-click **Stop Game.vbs** to stop the local server.

The launcher currently targets Windows. The local server binds only to 127.0.0.1; it is not public hosting. See [offline launcher notes](offline/README.md).

The regular hosted/PWA entry page is also the root index. Opening it directly as a `file://` URL is not supported for this WebAssembly build; use the launcher in the offline ZIP.
