# READ-ONLY: compare phone list (scan-report.csv) to local backup by file name + size, ignoring folder names.
import csv, os, sys
from collections import defaultdict, Counter

here = os.path.dirname(os.path.abspath(__file__))
local_root = sys.argv[1] if len(sys.argv) > 1 else r'D:\backups\iphone photo copy\jh'

phone = [r for r in csv.DictReader(open(os.path.join(here, 'scan-report.csv'), encoding='utf-8-sig')) if r['Status'] != 'local-only']
local = []
for d, _, files in os.walk(local_root):
    for n in files:
        p = os.path.join(d, n)
        local.append((n, os.path.getsize(p), p))

by_ns = defaultdict(list); by_n = defaultdict(list)
for n, s, p in local:
    by_ns[(n.lower(), s)].append(p); by_n[n.lower()].append((s, p))

used = set(); out = []
for r in phone:
    n, s = r['Name'], int(r['PhoneSize'] or 0)
    hit = next((p for p in by_ns[(n.lower(), s)] if p not in used), None)
    status = 'both-match'
    if not hit:
        c = next(((ls, p) for ls, p in by_n[n.lower()] if p not in used and ls < s), None)
        hit, status = (c[1], 'both-local-cut-off') if c else (None, 'phone-only')
    if hit: used.add(hit)
    out.append(dict(Status=status, PhoneFolder=r['Folder'], Name=n, PhoneSize=s, LocalPath=hit or '',
                    LocalSize=os.path.getsize(hit) if hit else ''))
for n, s, p in local:
    if p not in used:
        out.append(dict(Status='local-only', PhoneFolder='', Name=n, PhoneSize='', LocalPath=p, LocalSize=s))

with open(os.path.join(here, 'compare-report.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(out[0].keys())); w.writeheader(); w.writerows(out)

print('=== TOTALS (by name + size) ===')
cnt = Counter(); gb = Counter()
for o in out:
    cnt[o['Status']] += 1; gb[o['Status']] += int(o['PhoneSize'] or o['LocalSize'] or 0)
for k in sorted(cnt): print(f'{k:20} {cnt[k]:7} files {gb[k]/1e9:7.1f} GB')
print('phone files with unknown size:', sum(1 for r in phone if int(r['PhoneSize'] or 0) <= 0))
print('local files:', len(local), ' phone files:', len(phone))
print('=== local-only by extension ===')
for k, v in Counter(os.path.splitext(o['Name'])[1].upper() for o in out if o['Status'] == 'local-only').most_common(): print(f'{k:8} {v}')
print('=== local-only by local folder ===')
for k, v in sorted(Counter(os.path.basename(os.path.dirname(o['LocalPath'])) for o in out if o['Status'] == 'local-only').items()): print(f'{k:10} {v}')
print('=== cut-off examples ===')
for o in [o for o in out if o['Status'] == 'both-local-cut-off'][:10]: print(o['Name'], o['PhoneSize'], o['LocalSize'])
