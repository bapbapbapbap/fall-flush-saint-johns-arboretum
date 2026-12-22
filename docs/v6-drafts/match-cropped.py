import cv2,glob,os,sys,numpy as np
def feat(p,n=1400):
    g=cv2.imread(p,0); s=n/max(g.shape); g=cv2.resize(g,None,fx=s,fy=s,interpolation=cv2.INTER_AREA)
    return cv2.SIFT_create(2500).detectAndCompute(g,None)
def inl(a,b):
    m=[x for x,y in cv2.BFMatcher().knnMatch(a[1],b[1],k=2) if x.distance<.72*y.distance]
    if len(m)<8: return 0
    H,k=cv2.findHomography(np.float32([a[0][x.queryIdx].pt for x in m]),np.float32([b[0][x.trainIdx].pt for x in m]),cv2.RANSAC,4)
    return int(k.sum()) if k is not None else 0
def run(q,c):
    C={os.path.basename(f):feat(f) for f in c}
    for f in q:
        a=feat(f); s=sorted(((inl(a,b),n) for n,b in C.items()),reverse=True); print(os.path.basename(f),cv2.imread(f).shape[:2],s[:2],flush=True)
U='/mnt/user-data/uploads/photos/2026/'
P='/home/claude/work/pull2/'
run(sorted(glob.glob(P+'417311126*')),sorted(glob.glob(U+'2026-11/20261127*')))
run([P+'403397836_03_740657051.jpg'],sorted(glob.glob(U+'2026-09/20260925*')))
run(glob.glob(P+'403983794_0[14]*'),sorted(glob.glob(U+'2026-09/20260927_1147*')+glob.glob(U+'2026-09/20260927_1148*')))
