import math, json, numpy as np
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import unary_union
D='/private/tmp/claude-501/s/630170869428/scratchpad/l5/'
f=lambda v:f"{v:.2f}"
def pth(g):
    o=''
    for p in (g.geoms if hasattr(g,'geoms') else [g]):
        for r in (p.exterior,*p.interiors): o+='M'+'L'.join(f"{f(x)} {f(y)}" for x,y in list(r.coords)[:-1])+'Z'
    return o
def spline(P,n=900):
    """C2 natural cubic spline through P (chord-length parameter), resampled evenly."""
    P=np.array(P,float); h=np.sqrt(np.hypot(*np.diff(P,axis=0).T)); t=np.r_[0,np.cumsum(h)]; N=len(P); A=np.eye(N); B=np.zeros((N,2))
    for i in range(1,N-1): A[i,i-1:i+2]=[h[i-1],2*(h[i-1]+h[i]),h[i]]; B[i]=6*((P[i+1]-P[i])/h[i]-(P[i]-P[i-1])/h[i-1])
    M=np.linalg.solve(A,B); u=np.linspace(0,t[-1],6000); k=np.clip(np.searchsorted(t,u)-1,0,N-2); a=(t[k+1]-u)[:,None]; b=(u-t[k])[:,None]; H=h[k][:,None]
    C=M[k]*a**3/(6*H)+M[k+1]*b**3/(6*H)+(P[k]/H-M[k]*H/6)*a+(P[k+1]/H-M[k+1]*H/6)*b
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; v=np.linspace(0,s[-1],n); return np.c_[np.interp(v,s,C[:,0]),np.interp(v,s,C[:,1])]
def smooth(w,k): 
    q=np.r_[[w[0]]*k,w,[w[-1]]*k]; ker=np.hanning(2*k+1); return np.convolve(q,ker/ker.sum(),'valid')
def edges(C,w):
    T=np.gradient(C,axis=0); T/=np.hypot(*T.T)[:,None]; N=np.c_[-T[:,1],T[:,0]]; return C+N*w[:,None]/2,C-N*w[:,None]/2,T
def outline(C,w):
    d=[Point(p).buffer(max(x,.3)/2,quad_segs=12) for p,x in zip(C[::2],w[::2])]; return unary_union([unary_union([a,b]).convex_hull for a,b in zip(d,d[1:])])
STOPS=[(0,(255,226,160)),(.3,(242,193,78)),(.62,(236,170,112)),(1,(228,150,146))]
def hue(x):
    for (a,c),(b,d) in zip(STOPS,STOPS[1:]):
        if x<=b: t=(x-a)/(b-a); return np.array(c)*(1-t)+np.array(d)*t
    return np.array(STOPS[-1][1])
def lit(c,l):
    c=np.array(c,float); return c+(np.array([148,78,34])-c)*-l*1.5 if l<0 else c+(np.array([255,250,236])-c)*l
IDS=[0]
def ribbon(C,w,i0,i1,W=256,pad=0):
    """Shaded along its length: bright where the band faces the light, deep where it turns away. Clipped to a smooth outline."""
    L,R,T=edges(C,w+1.2); o=''; ang=np.unwrap(2*np.arctan2(T[:,1],T[:,0])); g=smooth(np.cos(ang-2*math.radians(118)),24)
    for i in range(i0,i1-1,3):
        j=min(i+5,i1-1); l=.36*max(g[i],0)**1.5-.34*max(-g[i],0)**1.4
        x=(C[i][0]*.8+C[i][1]*.35)/W; c=lit(hue(min(max(x-.08,0),1)),l); col='#%02X%02X%02X'%tuple(int(min(255,max(0,q))) for q in c)
        o+=f'<path d="M{f(L[i][0])} {f(L[i][1])}L{f(L[j][0])} {f(L[j][1])}L{f(R[j][0])} {f(R[j][1])}L{f(R[i][0])} {f(R[i][1])}Z" fill="{col}"/>'
    IDS[0]+=1; k=f"r{IDS[0]}"; Le,Re,_=edges(C,w); q=np.r_[Le[i0:i1],Re[i0:i1][::-1]]; d='M'+'L'.join(f"{f(x)} {f(y)}" for x,y in q[::2])+'Z'
    return f'<clipPath id="{k}"><path d="{d}"/></clipPath><g clip-path="url(#{k})">{o}</g>'
def cast(top,onto):
    IDS[0]+=1; k=f"s{IDS[0]}"; return f'<clipPath id="{k}"><path d="{pth(onto)}"/></clipPath><g clip-path="url(#{k})"><path d="{pth(top)}" fill="#2a1002" opacity=".8" filter="url(#b)"/></g>'
def bez(*p,n=40):
    t=np.linspace(0,1,n)[:,None]; a,b,c,d=map(np.array,p); return ((1-t)**3*a+3*t*(1-t)**2*b+3*t*t*(1-t)*c+t**3*d).tolist()
def save(n,body,defs='',W=256): open(D+n+'.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {W}"><defs><filter id="b" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3.2"/></filter>{defs}</defs>{body}</svg>')
def pen(C,lo,hi,p=1.2):
    T=np.gradient(C,axis=0); T/=np.hypot(*T.T)[:,None]; d=np.clip(T[:,1],-1,1); return smooth(lo+(hi-lo)*np.where(d>0,d,np.abs(d)*.45)**p,34)

def script(P,lo=5.5,hi=22,tail=26):
    C=spline(P,1400); w=pen(C,lo,hi); n=len(C); w*=np.r_[np.linspace(.25,1,170)**.7,np.ones(n-170)]; w[-190:]*=np.linspace(1,.62,190)
    X=[]                                                           # crossings of the centre line
    for i in range(0,n-40,4):
        d=np.hypot(*(C[i+60:]-C[i]).T)
        for q in np.where((d<2.2)&(d<=np.r_[d[1:],9e9])&(d<=np.r_[9e9,d[:-1]]))[0]: X.append((d[q],i,i+60+q))
    X.sort(); U=[]
    for d,i,k in X:
        if all(abs(i-a)+abs(k-b)>120 for a,b in U): U.append((i,k))
    U=[z for z in U if z[1]<n-150]; U.sort(key=lambda z:z[0]); o=lambda a,b:outline(C[max(a,0):min(b,n)],w[max(a,0):min(b,n)])
    q=n-200; G=85                                                   # the ribbon's end goes down first, under everything
    st=U[-1]; stem=o(st[0]-150,st[0]+110)
    body=ribbon(C,w,q-2,n)+cast(stem,o(q,n))+ribbon(C,w,0,q)
    for a,b in U:                                                  # the heavier downstroke is always in front
        f_,u_=(a,b) if w[a]>w[b] else (b,a)
        body+=cast(o(f_-G,f_+G),o(u_-G,u_+G))+ribbon(C,w,max(f_-G,0),min(f_+G,n))
    return body,outline(C,w),(C,w),U
def capital():
    x0,x1,top,bot=88,113,18,232
    L=[(x0,top+9),(x1,top),(x1,bot-30)]+bez((x1,bot-30),(x1,bot-14),(x1+10,bot-7),(x1+28,bot-7))+bez((x1+28,bot-7),(x1+62,bot-7),(x1+78,bot-16),(x1+84,bot-35))+[(x1+87,bot-35)]+bez((x1+87,bot-35),(x1+86,bot-18),(x1+83,bot-6),(x1+81,bot))+[(x0,bot)]
    Lp=Polygon(L).buffer(0); cx,cy,a,b,sh=126,139,104,41,-.13
    t=np.linspace(math.pi/2,2.5*math.pi,1401); C=np.c_[cx+a*np.sin(t),cy+b*np.sin(2*t)+sh*a*np.sin(t)]; w=8.5+10*np.abs((C[:,0]-cx)/a)**1.4; n=len(C)
    # t=pi/2 right end; crossings at t=pi (rising pass) and 2pi (falling pass)
    ip=int(1400*(math.pi/2)/(2*math.pi)); iq=int(1400*(1.5*math.pi)/(2*math.pi)); G=90
    near=lambda k:[q for q in range(n) if x0-7<C[q][0]<x1+7 and (ip<q<n//2)==(k==0) and q>ip]
    A,Bk=near(0),near(1); ya,yb=np.mean(C[A][:,1]),np.mean(C[Bk][:,1]); hi,lo=(A,Bk) if ya<yb else (Bk,A)
    seg=lambda r,p=0:outline(C[r[0]-p:r[-1]+1+p],w[r[0]-p:r[-1]+1+p])
    body=ribbon(C,w,0,n); o,u=(ip,iq) if lo[0]<n//2 else (iq,ip)
    body+=cast(outline(C[o-G:o+G],w[o-G:o+G]),outline(C[u-G:u+G],w[u-G:u+G]))+ribbon(C,w,o-G,o+G)
    body+=cast(Lp,seg(hi,24))+f'<path d="{pth(Lp)}" fill="url(#l)"/>'+cast(seg(lo,10),Lp)+ribbon(C,w,lo[0]-6,lo[-1]+7)
    return body,unary_union([Lp,outline(C,w)]),(C,w)
gL='<linearGradient id="l" gradientUnits="userSpaceOnUse" x1="84" y1="0" x2="200" y2="30"><stop offset="0" stop-color="#E0A23A"/><stop offset=".1" stop-color="#FFE7AE"/><stop offset=".22" stop-color="#F6CB62"/><stop offset=".6" stop-color="#E9AE48"/><stop offset="1" stop-color="#EBAA74"/></linearGradient>'
K=json.load(open('/Users/astrolyth/Projects/CoupleDaily/website/brand/v3/couple.json'))
from shapely import affinity as af
def person(nm,x,y,h,rot):
    g=Polygon(K[nm]).simplify(.9).buffer(1.6).buffer(-3.2).buffer(1.6); a,b,c,d=g.bounds; k=h/(d-b)
    return af.translate(af.rotate(af.scale(af.translate(g,-(a+c)/2,-d),k,k,origin=(0,0)),rot,origin=(0,0)),x,y)
def moon(x,y,q): return Point(x,y).buffer(q,quad_segs=64).difference(Point(x+q*.36,y-q*.26).buffer(q*.83,quad_segs=64))
big=lambda q:max(q.geoms,key=lambda z:z.area) if hasattr(q,'geoms') else q
TOP=[(86,124),(112,116),(146,92),(174,56),(174,26),(150,18),(134,46),(131,96),(125,146),(106,189)]
BASE=[(75,213),(42,207),(31,184),(49,162),(84,165),(120,188),(158,210),(198,212),(227,191),(225,163),(197,149),(163,159),(138,174),(116,187)]
def flat(U,C,w,gap):
    """One colour: the over-and-under shown by gaps instead of shadow."""
    n=len(C); o=lambda a,b,e=0:outline(C[max(a,0):min(b,n)],w[max(a,0):min(b,n)]+e); g=outline(C[::1],w); parts=[]; cut=[]
    for a,b in U:
        f_,u_=(a,b) if w[a]>w[b] else (b,a); cut.append((f_,u_))
    m=np.zeros(n,bool); segs=[]; last=0
    for f_,u_ in sorted(cut,key=lambda z:z[1]): segs.append((last,u_-1)); last=u_
    segs.append((last,n)); out=[]
    for a,b in segs:
        if b-a<12: continue
        q=o(a,b)
        for f_,u_ in cut:
            if not a<=f_<b: q=q.difference(o(f_-110,f_+110,2*gap))
        out.append(q)
    tail=o(n-200,n); st=U[-1]; front=unary_union([o(st[0]-170,st[0]+130,2*gap),o(st[1]-130,st[1]+120,2*gap)])
    out=[q.difference(tail.buffer(.2)) if k==len(out)-1 else q for k,q in enumerate(out)]; out.append(tail.difference(front))
    return unary_union([z for q in out for z in (q.geoms if hasattr(q,'geoms') else [q]) if z.area>14])
body,g,(C,w),U=script(TOP+BASE,5.5,21); print(U,[round(q) for q in g.bounds])
b_,_,(C2,w2),U2=script(TOP+BASE,10,25); fs=flat(U2,C2,w2,4.2); fl=flat(U,C,w,2.4)
gr=lambda c:'<linearGradient id="f" gradientUnits="userSpaceOnUse" x1="40" y1="20" x2="232" y2="210">'+''.join(f'<stop offset="{o}" stop-color="{x}"/>' for o,x in zip((0,.4,.72,1),c))+'</linearGradient>'
GO=('#FFE2A0','#F2C14E','#ECAA70','#E49A95'); BR=('#B98324','#A8741C','#AE6843','#B35C55')
save('mark',body); save('small',f'<path fill="url(#f)" d="{pth(fs.simplify(.05))}"/>',gr(GO)); save('black',f'<path d="{pth(fl.simplify(.04))}"/>'); save('light',f'<path fill="url(#f)" d="{pth(fl.simplify(.04))}"/>',gr(BR)); save('small-light',f'<path fill="url(#f)" d="{pth(fs.simplify(.05))}"/>',gr(BR))
def heart(tx,ty,r,th=.82):
    q=.86*r; h=(r+q*math.sin(th))/math.cos(th); return unary_union([unary_union([Point(tx,ty).buffer(.3),Point(tx+k*q,ty-h).buffer(r,quad_segs=32)]).convex_hull for k in(-1,1)])
gap=g.buffer(2.2); him=big(person('him',52,163,47,-4).difference(gap)); her=big(person('her',203,151,47,3).difference(gap)); mn=moon(212,52,15); ht=heart(160,140,4.6)
E=lambda a,b,c:f'<path d="{pth(him)}" fill="{a}"/><path d="{pth(her)}" fill="{b}"/><path d="{pth(mn)}" fill="{c}"/><path d="{pth(ht)}" fill="{b}"/>'
save('emblem',body+E('#F4CB6C','#EBAA92','#F8D891')); save('emblem-light',f'<path fill="url(#f)" d="{pth(fl.simplify(.04))}"/>'+E('#A8741C','#B35C55','#A8741C'),gr(BR))
