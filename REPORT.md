# Redmi Pad SE â€” debloat report

Device: `22081283G` / `yunluo_in` Â· HyperOS `OS1.0.10.0.ULYINXM` (V816.0.10.0) Â· Android 14 / SDK 34 Â· serial `<YOUR_ADB_SERIAL>`
Date: 2026-12-05

## Method (same as the Xiaomi 14 Civi / Realme debloat)

- Apply: `pm uninstall --user 0 <pkg>` â€” removes the app for user 0 only, APK stays on the system image.
- Rollback: `cmd package install-existing --user 0 <pkg>` â€” restores app + data-less install instantly.
- `pm disable-user` is **not** used: this ROM rejects it with
  `java.lang.SecurityException: Cannot disable system packages`
  (verified on `com.android.egg` before touching anything).
- Round-trip verified twice before applying: `com.android.egg` (system path) and `com.miui.analytics`
  (data path, system-flagged) â€” both uninstalled and restored successfully.
- Safety guard in `debloat.ps1` refuses Settings, SystemUI, launcher, Security, GMS, Play Store,
  GSF, setup wizard, updater, wallpaper, providers (media/settings/contacts/telephony/â€¦).

## Applied

35 system packages, record: `state/applied-20261205-182242.txt`

| Category | Packages |
|---|---|
| Ads / telemetry | `com.miui.msa.global`, `com.miui.analytics`, `com.miui.bugreport`, `com.miui.miservice`, `com.xiaomi.discover`, `com.xiaomi.joyose`, `com.xiaomi.mtb` |
| Duplicate MIUI tools | `com.miui.cleaner`, `com.miui.phrase`, `com.miui.backup` |
| Factory / engineering | `com.miui.cit`, `com.mediatek.engineermode`, `com.mediatek.atci.service`, `com.mediatek.mdmlsample`, `com.mediatek.ygps`, `com.mediatek.miravision.ui`, `com.mediatek.lbs.em2.ui`, `com.mediatek.voicecommand`, `com.debug.loggerui`, `com.bsp.catchlog` |
| AOSP leftovers | `com.android.egg`, `com.android.traceur`, `com.android.dreams.basic` |
| Google promo / ad plumbing | `com.google.android.printservice.recommendation`, `com.google.android.feedback`, `com.google.android.partnersetup`, `com.google.android.onetimeinitializer`, `com.google.android.apps.subscriptions.red`, `com.google.android.federatedcompute`, `com.google.android.ondevicepersonalization.services`, `com.google.android.adservices.api`, `com.google.mainline.adservices`, `com.android.hotwordenrollment.okgoogle`, `com.android.hotwordenrollment.xgoogle`, `com.android.providers.partnerbookmarks` |

## Verified on device

- 35/35 removed, 0 failed; read-back of `pm list packages -e --user 0` shows all 35 gone.
- System package count 309 â†’ 274.
- Rebooted: `sys.boot_completed=1`, crash buffer clean, MIUI launcher resumed.
- Settings opens (`com.android.settings/.MiuiSettings`), Play Store opens
  (`com.android.vending/...MainActivity`), GMS / Play Store / Maps / Chrome / Gmail / YouTube,
  Gallery / Calculator / Weather all still installed and enabled.
- Newest `lastUpdateTime` values unchanged â†’ nothing outside user 0 was touched.

## Rollback

```powershell
cd .
.\restore.ps1 -Serial <YOUR_ADB_SERIAL> -Record .\state\applied-20261205-182242.txt
```
All 35 can also be restored individually from the device:
`adb shell cmd package install-existing --user 0 <pkg>`.

## Honest notes

- No storage is freed: these APKs live on the read-only system image. The gain is fewer
  background services, ad/telemetry calls and RAM.
- `pm list packages -u` still shows them as *uninstalled for user 0* â€” that is the expected state,
  the package data stays in `/system` and is restored by `install-existing`.
- Third-party / preloaded user apps in `/data` were **not** touched â€” those cannot be restored with
  `install-existing`. They are handled as a separate opt-in pass.
- Not tested: long-term battery/SOT delta, any app that secretly depended on the removed
  MediaTek test/logging services (factory-only, no user app does).

## Files

- `debloat.txt` â€” the package list (comments per entry)
- `debloat.ps1` â€” apply script (`-DryRun` supported)
- `restore.ps1` â€” rollback script
- `state\applied-20261205-182242.txt` â€” exact packages removed
- `state\paths-*.txt`, `state\all-*.txt` â€” APK paths + full package snapshot before the change

