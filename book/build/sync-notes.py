"""iNaturalist is the master copy of the field notes. This brings the book and index.html into line with it.
  python sync-notes.py inat-pull/observations.json [inat-notes.json]
observations.json comes from scripts/update-inat-notes.ps1 (Pull). The optional second file holds note changes that are
queued but not on iNaturalist yet. Writes the notes into ../../index.html and the cross-links into notes.json.
Left out of the printed note: the link blocks (printed as page numbers instead) and lab paragraphs starting "Microscopy (",
which the microscopy section covers. Everything else prints exactly as it reads on iNaturalist."""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
INDEX = os.path.normpath(f'{HERE}/../../index.html')
LABELS = ('Before', 'After', 'Host', 'Hosting', 'Same day', 'Same site', 'Compare')

obs = {str(r['id']): r for r in json.load(open(sys.argv[1], encoding='utf-8-sig'))}
text = {k: r['description'] or '' for k, r in obs.items()}
HIS = {k: v for k, v in json.load(open(f'{HERE}/his-notes.json', encoding='utf-8')).items() if k.isdigit()}   # his own wording wins over the tidied iNaturalist text
if len(sys.argv) > 2:
    text.update({x['id']: x['new'] for x in json.load(open(sys.argv[2], encoding='utf-8-sig'))})

when = {}
if len(sys.argv) > 2:
    when = {x['id']: x['set']['observed_on_string'].replace(' ', 'T')[:16] for x in json.load(open(sys.argv[2], encoding='utf-8-sig')) if x.get('set')}

def split(t):
    note, links, label = [], [], None
    for line in t.replace('\r', '').split('\n'):
        s = line.strip()
        url = re.match(r'^https://www\.inaturalist\.org/observations/(\d+) ?(?:\((.*)\))?$', s)
        if s.rstrip(':') in LABELS and s.endswith(':'): label = s[:-1]
        elif url and label: links.append([label, int(url.group(1)), url.group(2) or ''])
        elif re.match(r'^Time series: visit \d+ of \d+\.$', s): pass
        else:
            if s: label = None
            note.append(s)
    paras = [p for p in re.split(r'\n{2,}', '\n'.join(note).strip()) if p and not p.startswith('Microscopy (')]
    return '\n'.join(paras), links

out, changed = {}, []
html = open(INDEX, encoding='utf-8', newline='').read()
def row(m):
    k = m.group(1)
    if k not in obs: return m.group(0)
    o = json.loads(m.group(2)); note, links = split(text[k]); note = HIS.get(k, note)
    if o[3] != note: changed.append(k); o[3] = note
    o[0] = when.get(k, str(obs[k]['time'])[:16])
    field = next((f.split(' = ', 1)[1] for f in obs[k]['fields'] or [] if 'commons.wikimedia.org' in f), '')
    out[k] = {'links': links, 'commons': field}
    return f"{k}:{json.dumps(o, ensure_ascii=False, separators=(',', ':'))},"
html = re.sub(r'^(\d{9}):(\[.*\]),?(?=\r?$)', row, html, flags=re.M)
open(INDEX, 'w', encoding='utf-8', newline='').write(html)
json.dump({'_comment': 'Cross-links between visits, read from the iNaturalist notes by sync-notes.py. Do not edit: change the note on iNaturalist and sync.',
           **out}, open(f'{HERE}/notes.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(f'{len(out)} visits, {len(changed)} notes changed, {sum(len(v["links"]) for v in out.values())} links')
