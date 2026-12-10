# Offline browser launcher (Windows)

1. Download the **CDDA-Offline-Windows** artifact from the latest successful **Build offline browser ZIP** GitHub Actions run.
2. Extract the ZIP to a normal folder.
3. Double-click **Start Game.vbs**. It starts the bundled local-only server invisibly and opens the root **index.html** launcher in your default browser.
4. The root index page embeds **game.html** in the page, so the game appears inside the launcher rather than opening as a separate tab.
5. Keep the extracted folder in place while playing. Use the in-game **Export Saves** option to make a portable save backup; save persistence across browser restarts still needs a real-browser test.
6. Double-click **Stop Game.vbs** when you want to stop the background server.

No terminal, developer tools, internet connection, Python, or Node.js are required on the computer playing the game. Windows PowerShell is built into supported Windows installations.

The ZIP contains the game engine, game data, font, and all interface libraries. The build workflow downloads those libraries while packaging; the finished ZIP does not load them from a CDN. The local server listens only on 127.0.0.1 (this computer), supplies the cross-origin isolation headers required by WebAssembly, and serves files from the extracted folder. It does not upload or transmit game files.

**Important:** opening the root `index.html` directly as a `file://` URL is not sufficient for this WebAssembly build. Start it with the included launcher so the browser receives the required local HTTP and isolation headers.
