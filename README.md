# Remove Microsoft AutoUpdate (macOS)

A single script to **completely** remove Microsoft AutoUpdate from macOS — processes, launch agents, caches, logs, installer receipts, and all.

## Why?

Microsoft AutoUpdate ships with every Office app and runs in the background even when you don't want it. It consumes resources, nags you with update dialogs, and reinstalls itself aggressively. This script removes every trace of it.

## Usage

```bash
curl -fsSL https://raw.githubusercontent.com/XuNeo/remove-ms-autoupdate/main/remove_ms_autoupdate.sh -o /tmp/remove_ms_autoupdate.sh
chmod +x /tmp/remove_ms_autoupdate.sh
sudo /tmp/remove_ms_autoupdate.sh
```

Or clone and run:

```bash
git clone https://github.com/XuNeo/remove-ms-autoupdate.git
cd remove-ms-autoupdate
sudo ./remove_ms_autoupdate.sh
```

## What It Removes

| Category | Paths |
|---|---|
| Application | `/Library/Application Support/Microsoft/MAU2.0` |
| Launch Agents | `com.microsoft.update.agent.plist` |
| Launch Daemons | `com.microsoft.autoupdate.helper.plist` |
| Helper Tools | `/Library/PrivilegedHelperTools/com.microsoft.autoupdate.helper` |
| Preferences | `com.microsoft.autoupdate2.plist`, `com.microsoft.autoupdate.fba.plist` |
| Caches & Logs | `~/Library/Caches/com.microsoft.autoupdate*`, `~/Library/Logs/Microsoft/autoupdate*` |
| Installer Receipts | `/var/db/receipts/com.microsoft.autoupdate*` |

## Safety

- Only runs on macOS (checks `uname`)
- Requires `sudo` (will refuse to run without it)
- Properly resolves the invoking user's home directory under `sudo`
- Unloads launch agents/daemons before deleting
- Reports a summary of removed / skipped items
- Verifies no leftover processes

## Note

After removal, Office apps (Word, Excel, etc.) will **no longer auto-update**. You'll need to download updates manually from [office.com](https://www.office.com). Reinstalling any Office app may bring AutoUpdate back.

## License

MIT
