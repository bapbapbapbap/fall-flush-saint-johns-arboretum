import sys,os,re
B0='/home/claude/fall-flush-saint-johns-arboretum/book/build'; os.environ['BOOK_WORK']='/home/claude/work/build/w'; os.environ['PORTFOLIO']='/home/claude/work/build/P'
src=open(B0+'/build.py',encoding='utf-8').read(); sys.argv=['b','x','screen']; __file__=B0+'/build.py'
exec(compile(src[:src.index("\nif __name__")],__file__,'exec'),globals())
U='/mnt/user-data/uploads/photos/2026/2026-09/'
new={1:(U+'20260925_155026.jpg','2026-09-25T15:52'),2:(U+'20260927_111038.jpg','2026-09-27T11:10'),3:(U+'20260927_113735.jpg','2026-09-27T11:35'),4:(U+'20260927_113939.jpg','2026-09-27T11:39'),5:(None,'2026-11-20T12:00'),6:(None,'2026-11-25T12:00')}
for k,(f,t) in new.items():
    im=ImageOps.exif_transpose(Image.open(f)).convert('RGB') if f else Image.new('RGB',(1200,1200),'#3a2f1e')
    if k==4: w,h=im.size; im=im.crop((round(w*.12),0,round(w*.12)+h,h))
    im.thumbnail((3000,3000)); im.save(f'{BK}/img/{k}.jpg',quality=92); PH_OF[k]=[k]; O[k]=[t,'','','',[k]]
for f in os.listdir(f'{BK}/img'):
    if re.match(r'sqc_[1-6]_',f): os.remove(f'{BK}/img/{f}')
_l=lapse_rows
def lapse_rows(): return [('Chicken of the woods',[1,2]),('One fallen tree',[3,4])]+_l()+[('Velvet foot',[5,6])]
canvas.Canvas.linkRect=lambda *a,**k:None
c=Book('/home/claude/work/build/cover.pdf',{}); plate_cover(c,'dark'); c.c.showPage(); c.c.save()
