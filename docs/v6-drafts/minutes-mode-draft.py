import json,re,sys,os,csv
from PIL import Image,ImageOps
D='/home/claude/work/draft'; SRCD='/mnt/user-data/uploads/photos/2026/2026-09/20260927_'
os.environ['BOOK_WORK']=D+'/w'; os.environ['PORTFOLIO']=D+'/P'
j={r['id']:r for r in json.load(open('/mnt/user-data/uploads/0ae959a0-403980005_403983794_403397836_403981218.json'))['results']}
def note(o): return re.split(r'\n\n(?:Same day|Related):',j[o]['description'])[0].strip()
CH,ST=403980005,403981218
# provisional ids: 9xxxxx = clock time of the phone original
pics={CH:['113611','113735','113629','113635','113738','113743'],ST:['113939','114000','114021','113945','113931','114047']}
WOWT=['113743','113931','114047']
for o in pics:
    for t in pics[o]:
        im=ImageOps.exif_transpose(Image.open(SRCD+t+'.jpg')).convert('RGB')
        if t in WOWT: im.save(f'{D}/w/img/full_{t}.jpg',quality=94)
        im.thumbnail((3000,3000),Image.LANCZOS); im.save(f'{D}/w/img/{t}.jpg',quality=92)
src=open(D+'/book/build/build.py',encoding='utf-8').read()
cut=src.index('\nif __name__') if '\nif __name__' in src else None
print('main guard',cut,len(src)); tail=src[-900:]
if cut is None:
    m=re.search(r'\n(?=[a-zA-Z_].*build\(sys|\nout=|\npm=)',src); cut=m.start() if m else None; print(tail); 
G=globals(); sys.argv=['build.py','x.pdf','screen']; __file__=D+'/book/build/build.py'
exec(compile(src[:cut],__file__,'exec'),G)
story={'g':'One fallen tree','id':'cotw','n':'Chicken of the woods','s':'Laetiporus sulphureus','tag':'Ants on the wing','cover':CH,'o':[CH,ST]}
O[CH]=['2026-09-27T11:35','Laetiporus sulphureus','Chicken of the woods',note(CH),[int(x) for x in pics[CH]]]
O[ST]=['2026-09-27T11:39','Lasius','Citronella ants',note(ST),[int(x) for x in pics[ST]]]
RG.add(CH)
FIG.clear()
for o in pics:
    PH_OF[o]=[int(x) for x in pics[o]]
    for p in PH_OF[o]: FIG[p]=len(FIG)+1
WOW.update(int(x) for x in WOWT)
STORY['cotw']="On September 27 the largest flush of chicken of the woods he had ever seen was fruiting along a fallen tree. A winged ant was standing on it. About 20 feet away, the stump of the same tree was covered in hundreds more.\n\nChicken of the woods is a brown rot. It takes the cellulose out of wood and leaves the rest red-brown and crumbling, like the stump the ants were climbing out of to fly."
# --- minutes, not days ---
def mins(o): h,m=map(int,O[o][0][11:16].split(':')); return h*60+m
def day(s,o): return mins(o)-mins(CH)
_t=Book.text
def text(s,x,y,t,*a,**k):
    if t=='DAY': t='MINUTE'
    t=re.sub(r'^(.*)DAY (\d+)   ·   SEP 27',r'\1MINUTE \2   ·   SEP 27',t).replace('4 days','4 minutes')
    return _t(s,x,y,t,*a,**k)
Book.text=text
_tl=timeline
def timeline(bk,story,cur,x,y,w):
    c=bk.c; c.setStrokeColor(FAINT); c.setLineWidth(.5); c.line(x,y,x+w,y)
    for o in story['o']:
        on=o==cur; c.setFillColor(GOLD if on else DIM); c.circle(x+w*day(story,o)/4,y,2.9 if on else 1.35,stroke=0,fill=1)
    c.setFont('Fig',5.8); c.setFillColor(DIM); c.drawString(x,y-9,'0'); c.drawRightString(x+w,y-9,'4 minutes')
STRIP=['113611','113735','113743','113931','114047']
def sec(t): return int(t[:2])*3600+int(t[2:4])*60+int(t[4:])
def timemap(bk,story,l,W,ybot,ylim):
    c=bk.c; n=len(STRIP); side=(W-G_*(n-1))/n; th=side*4/3; yt=ybot+.3*inch; ya=yt+th+.75*inch
    t0,t1=sec(STRIP[0]),sec(STRIP[-1]); ax=lambda s:l+W*(sec(s)-t0)/(t1-t0)
    c.setStrokeColor(INK); c.setLineWidth(.6); c.line(l,ya,l+W,ya)
    for m in range(37,41):
        X=l+W*(11*3600+m*60-t0)/(t1-t0); c.setStrokeColor(FAINT); c.setLineWidth(.5); c.line(X,ya,X,ya+4); _t(bk,X,ya+8,f'11:{m}','FigS',7.5,GOLD,center=True)
    for k,s in enumerate(STRIP):
        x=l+k*(side+G_); c.setStrokeColor(FAINT); c.setLineWidth(.45)
        c.line(x+side/2,yt+th,x+side/2,yt+th+.16*inch); c.line(x+side/2,yt+th+.16*inch,ax(s),ya-3)
        c.setFillColor(GOLD); c.circle(ax(s),ya,2.4,stroke=0,fill=1)
        c.drawImage(thumb(int(s),side,th),x,yt,side,th)
        _t(bk,x,yt-9,f'{s[:2]}:{s[2:4]}:{s[4:]}','FigS',6,GOLD,cs=.5)
G_=.085*inch
def run(pm):
    bk=Book(D+'/draft.pdf',pm); bk.n=2
    opener(bk,story)
    for k,o in enumerate(story['o'],1): visit_pages(bk,Visit(story,o,k))
    bk.c.save(); return bk.newpm
run(run({}))
