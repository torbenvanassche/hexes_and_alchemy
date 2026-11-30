# Saves and rollback

Continue on the title screen resumes the newest valid player checkpoint. Load Game opens the slot list, including recovery slots, older versions and backups. Pause → Save & Quit writes a dedicated exit checkpoint and closes the game after the write succeeds.

Pause → Checkpoints contains manual slots, automatic/quick/recovery saves, earlier versions and backup recovery. Manual saves use the entered name. Reusing a name preserves the last eight versions. The .bak file also retains the preceding write.

F5 creates a Quick save; F9 loads it. Autosaves are enabled by default every five minutes of unpaused play, rotate across five slots, and wait for world generation to settle. The pause page lets you disable them or choose a 1–30 minute interval. Preferences live outside snapshots so loading an old world does not reset them.

Every load that replaces a ready game first saves the current session as Before rollback. That recovery slot has its own version history. Restoring an earlier version does not overwrite its source. Automatic, quick and recovery slots use separate internal identifiers from named manual saves.

Select a slot to view its earlier versions or recover its .bak. Save validation errors appear before the world changes. If restoration itself fails, the loading screen offers a retry, a previous valid save when available, and a return to the title screen. Save & Quit waits briefly for pending world generation while gameplay stays paused. Game time resumes when the saved world opens.

## Persistence ownership

SaveGames coordinates slots, shortcuts, autosave timing and scene restoration. SaveHistory archives bounded versions. SnapshotMigrations upgrades old payloads at the load boundary. GameSnapshot owns world restoration order; SiteSnapshot owns the site field contract; CraftingManager owns its batch/queue snapshot.

Envelopes carry version, kind, timestamp, checksum and JSON payload. Writes use a temporary file, flush, archive the old version and rename. Envelope v1 and legacy development checkpoints remain readable; current payload schema is v2. Mutable carrier upgrades, recruitment standing, continuing-chapter rewards, active commissions and queued crafting persist.

Where the Road Begins uses the original Hexes and Alchemy user data directory. Saves normally live in `%APPDATA%/Godot/app_userdata/Hexes and Alchemy/saves` on Windows and `~/.local/share/godot/app_userdata/Hexes and Alchemy/saves` on Linux. Earlier versions live in the saves directory’s history subfolder. Content paths still resolve resources, so renaming shipped content requires an explicit migration.

## Manual checks

Use isolated APPDATA and LOCALAPPDATA for development runs. Save during travel/work/return, queued crafting and shipments; reload and inspect remaining work and reservation conservation. Overwrite a manual slot, restore an earlier version and verify Before rollback can recover the departed session. Inspect controls at 1280×720 and 960×540. Development checkpoints remain available in debug builds.
