# How to back up iPhone photos to this PC

Last done: Dec 5, 2026. Phone had about 32,800 files (about 333 GB).

## 1. Prep the iPhone

- **Settings > Photos > Transfer to Mac or PC > Keep Originals.**
  If set to "Automatic", Windows gets converted, smaller copies.
- **iCloud Photos is OFF** on this phone, so every photo is really on the phone.
  (If it is ever turned on with "Optimize iPhone Storage", a cable copy only gets small previews.)
- **Settings > Display & Brightness > Auto-Lock > Never.**
- Plug in with the cable. Unlock. Tap **Trust** if asked.
- **Do not lock the phone during the copy.** Locking it breaks the link and the copy gets stuck.
  If that happens: stop the script, unlock, and run it again.
- Turn Auto-Lock back on when done.

## 2. Prep the PC

- **Pause Windows Update for 1 day**: Settings > Windows Update > Pause updates.
  An overnight restart would kill the copy.
- **Close any File Explorer windows showing the iPhone.** They fight the script.
- Check free space on D: (about 333 GB needed last time).
- Sleep is handled: the script keeps the PC awake while it runs.

## 3. Set the paths

- Destination (new full copy): `D:\backups\iphone photo copy\jh-full`
- Old partial copy from Oct 2026 (keep, don't delete): `D:\backups\iphone photo copy\jh`
  It has about 3,600 files not on the phone anymore, or older converted versions.
- To use a different folder, pass `-Dest`:
  `copy.ps1 -Dest "D:\backups\some other folder"`

## 4. Run it

All scripts are in `C:\code\iphone-copy-helper`.

**Optional: scan first (read only, copies nothing).** Takes about 50 minutes.

    powershell -STA -ExecutionPolicy Bypass -File scan.ps1
    python compare.py

Gives `compare-report.csv`: what's on both, phone only, and PC only.

**Test on one folder first:**

    powershell -STA -ExecutionPolicy Bypass -File copy.ps1 -Only 201906_a

**Full copy:**

    powershell -STA -ExecutionPolicy Bypass -File copy.ps1

- Copies one file at a time. Waits for each file to finish. Retries 3 times.
- Safe to stop and rerun. Files already copied (same name + size) are skipped.
- Progress: `copy-log.txt`. Failed files: `copy-failed.csv`. Rerun to retry them.
- Speed last time: about 6 to 16 MB/s. Full copy is about 6 hours. Run it overnight.

## 5. Things we learned

- Dragging all folders in File Explorer times out. One folder at a time works but needs babysitting. The script fixes both.
- The phone renames its folders between connections (e.g. `202312__` then `202312_a`). Don't match by folder name. Match by file name + size.
- iPhone file numbers (IMG_1234) repeat over the years, so the same name can be two different photos.
- Locking the phone mid-copy = stuck. Restart the script.

## 6. After the copy

- Ask Claude to check that every phone file made it (compare the phone list to `jh-full`).
- Turn Auto-Lock back on.
- Un-pause Windows Update.
