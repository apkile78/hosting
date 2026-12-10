# Offline browser launcher (Windows)

1. Extract the complete **CDDA Offline Edition** ZIP to a normal folder.
2. Double-click **Start Game.vbs**. It starts a small local-only server invisibly and opens the game in your default browser.
3. Keep the extracted folder in place while playing. Your browser saves remain in that browser profile; use the in-game **Export Saves** option for a portable backup.
4. Double-click **Stop Game.vbs** when you want to stop the background server.

No terminal, developer tools, internet connection, Python, or Node.js are required. Windows PowerShell is built into supported Windows installations.

The server listens only on 127.0.0.1 (this computer), and adds the cross-origin isolation headers required by the WebAssembly build. The game files are served from the extracted folder; the launcher does not upload or transmit them.
