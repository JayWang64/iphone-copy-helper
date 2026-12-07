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

## 7. DELETE PHOTOS (after backup transfer confirmed)

Only do this after the backup is checked on the PC **and** a second copy (NAS) is checked too.

Delete on the **phone**, in the Photos app, using a Shortcut. **Not** from File Explorer on the PC.

- The PC only sees date folders. It can't see albums or favorites, so it can't skip your keepers.
- Deleting over the cable is slow and often freezes.
- The Photos app moves deleted items to **Recently Deleted** first, so you have 30 days to undo.
- Deleting a photo removes it from **every** album it is in.

### Step A: Mark the photos you want to keep

1. Photos app > **Albums**. Open an album you want to keep on the phone.
2. Tap **Select** (top right). Tap **Select All**.
3. Tap **...** (bottom right) > **Favorite**.
4. Repeat for every album you want to keep. Also favorite any single photos you want to keep.
5. Check: **Albums > Favorites**. The count there is what will stay on the phone.

### Step B: Build the shortcut

1. Open the **Shortcuts** app. Tap **+** (top right) to make a new shortcut.
2. Tap the name at the top. Rename it **Delete backed-up photos**.
3. Tap **Add Action**. Search **Find Photos**. Tap it.
4. In the Find Photos box, tap **Add Filter**. Set up these filters (tap each part of a filter to change it):
   - **Is Favorite** · **is** · **off** (toggle off). This skips your keepers.
   - **Date Taken** · **is before** · **Dec 5, 2026**. This skips anything newer than the backup.
   - **Date Taken** · **is after** · **Dec 31** of the year *before* the one you are deleting.
     Example: to delete 2019, set **is after Dec 31, 2018** and **is before Jan 1, 2020**.
5. Make sure the box says **All of the following are true** (not "Any").
6. Leave **Limit** off.
7. Tap the search bar at the bottom. Search **Delete Photos**. Tap it.
   It should say **Delete Photos** with the blue **Photos** bubble from the step above.
8. Tap **Done**.

The shortcut should look like this:

    Find Photos where
        All of the following are true
        Is Favorite is off
        Date Taken is after  Dec 31, 2018
        Date Taken is before Jan 1, 2020
    Delete Photos

### Step C: Test it on a small year first

1. Pick a year with few photos (for example 2011 or 2012). Set the dates for that year.
2. Tap the shortcut to run it. Allow it to access Photos if asked.
3. The phone asks **Delete N photos?** Check the number makes sense. Tap **Delete**.
4. Open Photos > Library and check that year. Only favorites should be left.

### Step D: Do the rest, one year at a time

1. Edit the shortcut. Change the two dates to the next year.
2. Run it. Check the count. Tap **Delete**.
3. Repeat for each year.

- One year at a time. Running all years at once can freeze the phone.
- If a big year freezes, split it in half (Jan to Jun, then Jul to Dec).
- For the current year, keep **is before Dec 5, 2026**. Anything newer is not in the backup.

### Step E: Free up the space

Deleted items still use space for 30 days.

1. Photos > **Albums** > scroll down > **Recently Deleted**. Unlock with Face ID.
2. Look through it if you want.
3. Tap **Select** > **Delete All**.

### Not backed up, do not lose

- `DCIM\201602_a\IMG_4868.MOV` (Feb 2016 video) would not copy. It came out 0 bytes every time.
  Play it on the phone first. If it plays, favorite it or AirDrop / email it to yourself before deleting 2016.
