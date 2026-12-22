"""Checks the links inside the iNaturalist notes that update-inat-notes.ps1 pulled.
  python check-inat-links.py inat-pull/observations.json                    the notes as they are now
  python check-inat-links.py inat-pull/observations.json inat-notes.json    as they will be after the update
Read-only, standard library only. The label rules are in docs/adding-a-series.md."""
import json, re, sys

OPPOSITE = {'Before': 'After', 'After': 'Before', 'Host': 'Hosting', 'Hosting': 'Host',
            'Same day': 'Same day', 'Same site': 'Same site', 'Compare': 'Compare'}
obs = {str(r['id']): r for r in json.load(open(sys.argv[1], encoding='utf-8-sig'))}
notes = {k: r['description'] or '' for k, r in obs.items()}
if len(sys.argv) > 2:
    for x in json.load(open(sys.argv[2], encoding='utf-8-sig')):
        notes[x['id']] = x['new']
        if x.get('set'):
            obs[x['id']]['time'] = x['set']['observed_on_string']

links, problems, outside = {}, [], []
for k, text in notes.items():
    label = None
    for line in map(str.strip, text.split('\n')):
        head = re.match(r'^([A-Z][a-z ]+):$', line)
        if head:
            label = head.group(1)
            continue
        url = re.match(r'^https://www\.inaturalist\.org/observations/(\d+)(.*)$', line)
        if url:
            links.setdefault(k, {})[url.group(1)] = (label, url.group(2).strip())
        elif 'inaturalist.org/observations/' in line:
            problems.append(f'{k}: link not on its own line: {line[:90]}')
for a, targets in links.items():
    for b, (label, text) in targets.items():
        if label not in OPPOSITE:
            problems.append(f'{a} -> {b}: label "{label}" is not in the standard')
        if b not in obs:
            outside.append(f'{a} -> {b} {text}')
            continue
        back = links.get(b, {}).get(a)
        if not back:
            problems.append(f'{a} -> {b} ({label}): no link back')
        elif label in OPPOSITE and back[0] != OPPOSITE[label]:
            problems.append(f'{a} -> {b}: {label} one way, {back[0]} the other')
        day = re.search(r'(\d{4}-\d\d-\d\d)\)$', text)
        if not day or day.group(1) != obs[b]['time'][:10]:
            problems.append(f'{a} -> {b}: date in "{text}" is not {obs[b]["time"][:10]}')
print(f'{len(obs)} observations, {sum(map(len, links.values()))} links, {len(problems)} problems')
print('\n'.join(problems))
if outside:
    print('\nLinks to observations that were not pulled (not checked):\n' + '\n'.join(outside))
print('\nNo Commons field:', ', '.join(k for k in obs if not any('Commons' in f for f in obs[k]['fields'] or [])) or 'none')
sys.exit(1 if problems else 0)
