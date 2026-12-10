# Offline browser launcher (Windows)

1. Download the **CDDA-Offline-Windows** ZIP from the repository's latest successful **Build offline browser ZIP** GitHub Actions run.
2. Extract the ZIP to a normal folder.
3. Double-click **Start Game.vbs**. It starts a small local-only server invisibly and opens the game in your default browser.
4. Keep the extracted folder in place while playing. Use the in-game **Export Saves** option to make a portable save backup; save persistence across browser restarts has not yet been independently verified for this build.
5. Double-click **Stop Game.vbs** when you want to stop the background server.

No terminal, developer tools, internet connection, Python, or Node.js are required on the computer playing the game. Windows PowerShell is built into supported Windows installations.

The ZIP contains the game engine, game data, font, and all interface libraries. The build workflow downloads those libraries while packaging; the finished ZIP does not load them from a CDN. The local server listens only on 127.0.0.1 (this computer), provides the cross-origin isolation headers required by the WebAssembly build, and serves files from the extracted folder. It does not upload or transmit game files.
