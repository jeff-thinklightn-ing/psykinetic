"""Each loop's and bed's takes by mean level, kept in art/audio/takes.json (967).

A loop's or a bed's take (Music's aside: Jeff's music is played, never read)
carries "mean_db": its mean level over the whole take in dB (ffmpeg's
volumedetect mean_volume, one decimal). What a player hears of it is the gain
it plays at plus that mean (heard = gain + the take's mean), so two takes of one
slot played at one gain are heard as far apart as their means: a slot whose
takes lie far apart is heard louder or softer by the draw (the square's fire,
11-17: one take 27 dB over its others). tests/sound_kit_test reads the field
and the spread. tools/sound_take.ps1 writes it for a new take; this fills a
take listed without one, from its copy in the game (art/audio/external/<slot>/
once tools/sound_sync.ps1 has run, or the repo's own folder).

  python -B tools/take_means.py            fill what is missing; print each slot's spread
  python -B tools/take_means.py --check    measure every listed mean again, exit 1 where one
                                           is missing or its file reads over 0.3 dB from it
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAKES = os.path.join(ROOT, 'art', 'audio', 'takes.json')
SLOTS = os.path.join(ROOT, 'art', 'audio', 'slots.json')
CHECK_SLACK_DB = 0.3


def measured(slot, spec, take, sources):
    """The take's mean level (dB), or None when its file is not here."""
    source = sources.get(take.get('from', ''), {})
    folder = os.path.join(ROOT, str(source.get('path', '')).replace('res://', ''))
    path = os.path.join(folder, slot, take['file'])
    if not os.path.exists(path):
        path = os.path.normpath(os.path.join(folder, take['file']))
    if not os.path.exists(path):
        return None
    run = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', path, '-af', 'volumedetect', '-f', 'null', '-'],
                         capture_output=True, text=True)
    found = re.search(r'mean_volume: (-?[\d.]+) dB', run.stderr)
    return round(float(found.group(1)), 1) if found else None


def levelled(spec, slot):
    """Whether [slot]'s takes carry a mean: a loop or a bed, not Music's."""
    return spec.get('type') in ('loop', 'bed') and not slot.startswith('music.') and str(spec.get('bus', '')).lower() != 'music'


def main():
    check = '--check' in sys.argv[1:]
    with open(TAKES, encoding='utf-8') as f:
        data = json.load(f)
    with open(SLOTS, encoding='utf-8') as f:
        manifest = json.load(f)
    sources = manifest.get('sources', {})
    changed = False
    faults = []
    for slot, spec in sorted(manifest.get('slots', {}).items()):
        if not levelled(spec, slot):
            continue
        takes = data['takes'].get(slot, [])
        for take in takes:
            if 'mean_db' in take and not check:
                continue
            mean = measured(slot, spec, take, sources)
            if mean is None:
                if 'mean_db' not in take:
                    faults.append('%s %s: no mean and no file here to read it from' % (slot, take['file']))
                continue
            if 'mean_db' not in take:
                if check:
                    faults.append('%s %s: no mean_db (its file reads %.1f dB)' % (slot, take['file'], mean))
                    continue
                take['mean_db'] = mean
                changed = True
            elif abs(float(take['mean_db']) - mean) > CHECK_SLACK_DB:
                faults.append('%s %s: mean_db %.1f, its file reads %.1f dB' % (slot, take['file'], float(take['mean_db']), mean))
        means = [float(t['mean_db']) for t in takes if 'mean_db' in t]
        if len(means) > 1:
            print('%-24s spread %4.1f dB  %s' % (slot, max(means) - min(means),
                  '  '.join('%s %.1f' % (t['file'], float(t['mean_db'])) for t in takes if 'mean_db' in t)))
    if changed:
        with open(TAKES, 'w', encoding='utf-8', newline='\n') as f:
            f.write(json.dumps(data, indent='\t', ensure_ascii=False) + '\n')
        print('take_means: wrote', os.path.relpath(TAKES, ROOT))
    for fault in faults:
        print('take_means:', fault)
    if check:
        print('TAKE_MEANS: %s' % ('PASS' if not faults else 'FAIL (%d)' % len(faults)))
    return 1 if faults and check else 0


if __name__ == '__main__':
    sys.exit(main())
