# RedmiPad-Debloat

Safe, reversible **non-root** ADB debloat toolkit for Xiaomi HyperOS / Android 14 tablets (tested on Redmi Pad SE `22081283G` / `yunluo_in`).

## How it works

- Uses `pm uninstall --user 0 <pkg>` to remove preinstalled bloatware for user 0 without modifying `/system`.
- Every run records the exact package list to `state/applied-<timestamp>.txt`.
- **`restore.ps1`** restores all uninstalled packages in one command using `cmd package install-existing --user 0 <pkg>`.
- Built-in safety allowlist guard in `debloat.ps1` refuses to touch core OS packages (Settings, SystemUI, Launcher, GMS, Play Store, setup wizard, or system providers).

## Usage

```powershell
# Preview changes without modifying the device
.\debloat.ps1 -Serial <YOUR_ADB_SERIAL> -DryRun

# Apply package cleanup
.\debloat.ps1 -Serial <YOUR_ADB_SERIAL>

# Roll back using the newest state record
.\restore.ps1 -Serial <YOUR_ADB_SERIAL>
```

See [REPORT.md](REPORT.md) for the verified package breakdown and rollback notes.
