"""Checks the fonts and a built PDF before release:  python3 check_pdf.py [out.pdf]
Fails if two font files in fonts/ share an internal (PostScript) name: ReportLab then embeds
only one of them and sets everything registered under that name in that one cut, as book v5
did (seven cuts collapsed into three). With a PDF, also fails if a font is not embedded or if
any page's text layer has an unreadable character. Needs fontTools, pypdf and pypdfium2."""
import glob, os, sys
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
problems = []

names = {}
for f in sorted(glob.glob(f'{HERE}/fonts/*.ttf')):
    names.setdefault(TTFont(f)['name'].getDebugName(6), []).append(os.path.basename(f))
for ps, files in names.items():
    if len(files) > 1:
        problems.append(f'fonts/: {", ".join(files)} all call themselves {ps}')

if len(sys.argv) > 1:
    from pypdf import PdfReader
    import pypdfium2
    path = sys.argv[1]
    embedded = set()
    for i, page in enumerate(PdfReader(path).pages, 1):
        for f in ((page.get('/Resources') or {}).get('/Font') or {}).values():
            f = f.get_object()
            name = str(f.get('/BaseFont'))
            d = f.get('/FontDescriptor')
            d = d.get_object() if d is not None else {}
            if not any(k in d for k in ('/FontFile', '/FontFile2', '/FontFile3')):
                problems.append(f'p. {i}: font {name} is not embedded')
            embedded.add(name.split('+')[-1])
    doc = pypdfium2.PdfDocument(path)
    for i in range(len(doc)):
        if '�' in doc[i].get_textpage().get_text_range():
            problems.append(f'p. {i+1}: text layer has an unreadable character')
    print(f'{len(doc)} pages; embedded: {", ".join(sorted(embedded))}')
    unused = set(names) - embedded
    if unused:
        print('note: in fonts/ but not in this PDF:', ', '.join(sorted(unused)))

for p in problems:
    print('PROBLEM', p)
sys.exit(1 if problems else 0)
