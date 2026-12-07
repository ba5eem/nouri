import math, random
CREAM='#F7F2E6'; SURF='#FFFDF7'; INK='#202020'; INK2='#5E5A52'
G={ # group: fill, ink, slab, light
 'fruit':dict(fill='#E37083',ink='#561520',slab='#D93D57',light='#F296BD',name='Fruit',shape='blossom'),
 'veg':dict(fill='#A8BF8A',ink='#3F4D2D',slab='#8BA962',light='#C9D8B5',name='Vegetables',shape='clover'),
 'grain':dict(fill='#FFCB7C',ink='#825107',slab='#FFB33F',light='#F2D88F',name='Grains',shape='sunny'),
 'protein':dict(fill='#99B7F5',ink='#17429B',slab='#6190F0',light='#C6D6F8',name='Protein',shape='pebble'),
 'dairy':dict(fill='#D5C6E7',ink='#694594',slab='#B59BD5',light='#E9E1F3',name='Dairy',shape='puff'),
 'other':dict(fill='#FFB876',ink='#814207',slab='#FF9839',light='#FFD9B5',name='Other',shape='drop'),
}
MEALS=[ # key,label,color,ink,glyph
 ('breakfast','Breakfast','#F2D88F','#755C14','sun'),
 ('msnack','Morning snack','#FFB876','#814207','sunsmall'),
 ('lunch','Lunch','#89B7C2','#2B464D','arch'),
 ('asnack','Afternoon snack','#F296BD','#831745','blossomsmall'),
 ('dinner','Dinner','#99B7F5','#17429B','crescent'),
 ('esnack','Evening snack','#D5C6E7','#694594','twinkle'),
]
GRAMMAR={'blossom':(6,.6,.9),'clover':(4,.50,.8),'sunny':(12,.86,.55),'pebble':(3,.84,.45),'puff':(8,.86,.85),
         'sun':(16,.88,.6),'sunsmall':(10,.82,.6),'blossomsmall':(5,.6,.75),'twinkle':(4,.32,.05)}
def mix(a,b,t):
    a=[int(a[i:i+2],16) for i in (1,3,5)]; b=[int(b[i:i+2],16) for i in (1,3,5)]
    return '#%02X%02X%02X'%tuple(round(x+(y-x)*t) for x,y in zip(a,b))
def star(n,inner,rounding,cx,cy,R,rot=-90,seed=None,wob=0.03):
    rng=random.Random(seed)
    k=0.35+(1-rounding)*2.4
    ph=[rng.uniform(0,6.28) for _ in range(3)] if seed is not None else [0,0,0]
    pts=[]
    N=max(120,n*24)
    for i in range(N):
        th=2*math.pi*i/N
        lobe=((1+math.cos(n*th))/2)**k
        r=R*(inner+(1-inner)*lobe)
        if seed is not None:
            r*=1+wob*(0.6*math.sin(2*th+ph[0])+0.4*math.sin(3*th+ph[1]))
        a=th+math.radians(rot)
        pts.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    return 'M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)+'Z'
def unitpath(d,cx,cy,R,rot=0):
    # d uses unit coords in [-1,1]; transform via regex on numbers pairs
    import re
    toks=re.findall(r'[A-Za-z]|-?[\d.]+',d); out=[];nums=[];cmd=''
    ca,sa=math.cos(math.radians(rot)),math.sin(math.radians(rot))
    i=0
    res=''
    while i<len(toks):
        t=toks[i]
        if t.isalpha():
            res+=t; cmd=t; i+=1; continue
        if cmd in 'Aa':
            rx,ry,xr,la,sw,x,y=[float(v) for v in toks[i:i+7]]; i+=7
            X=cx+R*(x*ca-y*sa);Y=cy+R*(x*sa+y*ca)
            res+=f'{rx*R:.1f} {ry*R:.1f} {xr} {int(la)} {int(sw)} {X:.1f} {Y:.1f} '
        elif cmd in 'Vv':
            res+=f'{cy+R*float(t):.1f} ';i+=1
        else:
            x,y=float(toks[i]),float(toks[i+1]);i+=2
            X=cx+R*(x*ca-y*sa);Y=cy+R*(x*sa+y*ca)
            res+=f'{X:.1f} {Y:.1f} '
    return res
DROP='M0 -1C0.45 -0.45 0.8 -0.05 0.8 0.3C0.8 0.72 0.42 1 0 1C-0.42 1 -0.8 0.72 -0.8 0.3C-0.8 -0.05 -0.45 -0.45 0 -1Z'
ARCH='M-0.8 0.75L-0.8 0A0.8 0.8 0 0 1 0.8 0L0.8 0.75Z'
CRES='M0.25 -0.9A0.9 0.9 0 1 0 0.9 0.35A0.7 0.7 0 0 1 0.25 -0.9Z'
def shape(name,cx,cy,R,rot=0,seed=None):
    if name=='drop': return unitpath(DROP,cx,cy,R,rot)
    if name=='arch': return unitpath(ARCH,cx,cy,R,rot)
    if name=='crescent': return unitpath(CRES,cx,cy,R,rot)
    n,inner,rnd=GRAMMAR[name]
    return star(n,inner,rnd,cx,cy,R,-90+rot,seed)
def gshape(g,cx,cy,R,rot=0,seed=None,fill=None,extra=''):
    return f'<path d="{shape(G[g]["shape"],cx,cy,R,rot,seed)}" fill="{fill or G[g]["fill"]}" {extra}/>'
def mglyph(i,cx,cy,R,fill=None,extra=''):
    k,l,c,ink,gl=MEALS[i]
    return f'<path d="{shape(gl,cx,cy,R)}" fill="{fill or c}" {extra}/>'
def pip(cx,cy,R,mood='content',look=(0,0)):
    body=f'<path d="{star(8,.88,1.0,cx,cy,R,-90,seed=7,wob=0.02)}" fill="#F2D88F"/>'
    ex=R*0.28; ey=-R*0.08; lx,ly=look
    if mood=='asleep':
        eyes=''.join(f'<path d="M{cx+s*ex-R*.12:.1f} {cy+ey:.1f}q{R*.12:.1f} {R*.1:.1f} {R*.24:.1f} 0" fill="none" stroke="{INK}" stroke-width="{R*.07:.1f}" stroke-linecap="round"/>' for s in (-1,1))
        mouth=f'<circle cx="{cx:.1f}" cy="{cy+R*.3:.1f}" r="{R*.07:.1f}" fill="{INK}"/>'
    elif mood=='delighted':
        eyes=''.join(f'<path d="M{cx+s*ex-R*.12:.1f} {cy+ey+R*.04:.1f}q{R*.12:.1f} {-R*.16:.1f} {R*.24:.1f} 0" fill="none" stroke="{INK}" stroke-width="{R*.08:.1f}" stroke-linecap="round"/>' for s in (-1,1))
        mouth=f'<path d="M{cx-R*.22:.1f} {cy+R*.18:.1f}q{R*.22:.1f} {R*.36:.1f} {R*.44:.1f} 0z" fill="{INK}"/>'
    else:
        eyes=''.join(f'<circle cx="{cx+s*ex+lx:.1f}" cy="{cy+ey+ly:.1f}" r="{R*.09:.1f}" fill="{INK}"/>' for s in (-1,1))
        curve=.14 if mood=='content' else .05
        mouth=f'<path d="M{cx-R*.16+lx:.1f} {cy+R*.22+ly:.1f}q{R*.16:.1f} {R*curve:.1f} {R*.32:.1f} 0" fill="none" stroke="{INK}" stroke-width="{R*.07:.1f}" stroke-linecap="round"/>'
    cheeks=''.join(f'<circle cx="{cx+s*R*.5:.1f}" cy="{cy+R*.18:.1f}" r="{R*.1:.1f}" fill="#F296BD" opacity=".55"/>' for s in (-1,1)) if mood in('content','delighted') else ''
    return body+cheeks+eyes+mouth
def plate(cx,cy,R,items,seed=1,shadow=True,rim=True):
    """items: list of (group, amount_units) -> shapes packed in plate"""
    rng=random.Random(seed)
    out=[]
    if shadow:
        out.append(f'<circle cx="{cx}" cy="{cy+R*0.06:.1f}" r="{R*1.0:.1f}" fill="#202020" opacity=".06"/>')
    out.append(f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="{SURF}"/>')
    if rim: out.append(f'<circle cx="{cx}" cy="{cy}" r="{R*0.84:.1f}" fill="none" stroke="#EFE7D6" stroke-width="{max(1.5,R*0.012):.1f}"/>')
    placed=[];shapes_out=[]
    sized=sorted([(g,max(.18,min(1.6,a))) for g,a in items],key=lambda x:-x[1])
    for idx,(g,a) in enumerate(sized):
        r=R*0.25*math.sqrt(a)
        best=None
        for step in range(600):
            ang=rng.uniform(0,2*math.pi) if step<5 else step*0.5+rng.uniform(0,0.4)
            dist=0 if (step==0 and not placed) else min(R*0.9-r, (step*0.9+rng.uniform(0,3))*R/150)
            x=cx+dist*math.cos(ang); y=cy+dist*math.sin(ang)
            if math.hypot(x-cx,y-cy)+r>R*0.93: continue
            if all(math.hypot(x-px,y-py)>(r+pr)*0.74 for px,py,pr in placed):
                best=(x,y);break
        if not best: continue
        x,y=best; placed.append((x,y,r))
        rot=rng.uniform(-14,14)
        shapes_out.append(gshape(g,x,y,r,rot,seed=seed*31+idx))
    if placed:
        tw=sum(p[2]**2 for p in placed)
        mx=sum(p[0]*p[2]**2 for p in placed)/tw; my=sum(p[1]*p[2]**2 for p in placed)/tw
        dx,dy=cx-mx,cy-my
        placed=[(x+dx,y+dy,r) for x,y,r in placed]
        out.append(f'<g transform="translate({dx:.1f} {dy:.1f})">'+''.join(shapes_out)+'</g>')
    return ''.join(out), placed
def hills(top,color,w=390,h=844,amp=26,seed=0):
    t=[.10,.17,.26]; out=[]
    for i,tt in enumerate(t):
        y=top+i*58
        c=mix(CREAM,color,tt)
        out.append(f'<path d="M0 {y+10} Q{w*0.3+i*20} {y-amp} {w*0.62} {y+4} T{w} {y-6} V{h} H0Z" fill="{c}"/>')
    return ''.join(out)
# icons
def ic(name,c,s=24,sw=2):
    P={'today':'<circle cx="12" cy="12" r="4.2"/><path d="M12 3v2.2M12 18.8V21M3 12h2.2M18.8 12H21M5.6 5.6l1.6 1.6M16.8 16.8l1.6 1.6M5.6 18.4l1.6-1.6M16.8 7.2l1.6-1.6"/>',
       'diary':'<rect x="4.5" y="4" width="15" height="16.5" rx="4"/><path d="M8.5 2.8v3M15.5 2.8v3M4.5 9.5h15"/>',
       'insights':'<path d="M3.5 15c2.2-6 4.3-6 6.5 0s4.3 6 6.5 0 3-4 4-4"/>',
       'me':'<circle cx="12" cy="8.5" r="3.8"/><path d="M4.8 20c1.4-3.6 4-5.3 7.2-5.3s5.8 1.7 7.2 5.3"/>',
       'cam':'<path d="M3.5 8.5h3.6l1.8-2.8h6.2l1.8 2.8h3.6v10.8h-17z"/><circle cx="12" cy="13.6" r="3.4"/>',
       'search':'<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5 5"/>',
       'plus':'<path d="M12 5v14M5 12h14"/>',
       'chev':'<path d="M6 9l6 6 6-6"/>','back':'<path d="M15 5l-7 7 7 7"/>','undo':'<path d="M9 7L4.5 11.5 9 16"/><path d="M5 11.5h9a5 5 0 0 1 0 10h-2"/>'}
    return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{P[name]}</svg>'
TABS=[('Today','today','sunny','#FFCB7C'),('Diary','diary','puff','#D5C6E7'),('Insights','insights','clover','#A8BF8A'),('Me','me','blossom','#F296BD')]
def tabbar(active=0):
    items=''
    for i,(l,icon,sh,col) in enumerate(TABS):
        if i==active:
            blob=f'<svg width="56" height="44" viewBox="0 0 56 44" aria-hidden="true" style="position:absolute;top:0px;left:50%;margin-left:-28px"><path d="{star(*GRAMMAR[sh],28,22,24 if sh!="sunny" else 23,-90,seed=3)}" fill="{col}"/></svg>'
            items+=f'<a href="#" aria-current="page" style="position:relative;flex:1;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;padding-top:9px;gap:0;text-decoration:none;color:{INK}">{blob}<span style="position:relative">{ic(icon,INK,22,2.1)}</span><span style="position:relative;margin-top:9px;font-size:11px;font-weight:700">{l}</span></a>'
        else:
            items+=f'<a href="#" aria-label="{l}" style="flex:1;display:flex;align-items:center;justify-content:center;text-decoration:none">{ic(icon,INK2,22,1.9)}</a>'
    return f'<nav style="position:absolute;left:20px;right:20px;bottom:22px;height:66px;border-radius:28px;background:rgba(255,253,247,.94);box-shadow:0 1px 2px rgba(32,32,32,.05),0 16px 32px rgba(32,32,32,.10);display:flex">{items}</nav>'
def addbutton(top,label,meal_i,left=20,right=20):
    k,l,c,ink,gl=MEALS[meal_i]
    g=f'<svg width="30" height="30" viewBox="0 0 30 30" aria-hidden="true"><path d="{shape(gl,15,15,12)}" fill="{c}"/></svg>'
    return f'''<div style="position:absolute;top:{top+5}px;left:{left}px;right:{right}px;height:64px;border-radius:32px;background:#000"></div>
<div style="position:absolute;top:{top}px;left:{left}px;right:{right}px;height:64px;border-radius:32px;background:{INK};display:flex;align-items:stretch">
 <a href="#" style="flex:1;display:flex;align-items:center;gap:12px;padding-left:18px;text-decoration:none;color:{CREAM};font-size:18px;font-weight:700">{g}{label}</a>
 <span style="width:1px;margin:16px 0;background:rgba(247,242,230,.22)"></span>
 <a href="#" aria-label="Snap a photo" style="width:72px;display:flex;align-items:center;justify-content:center">{ic('cam',CREAM,26,2)}</a>
</div>'''
FONTS='family=Bricolage+Grotesque:opsz,wght@12..96,500..800&family=Nunito:wght@400..800'
BODY="ui-rounded, 'SF Pro Rounded', 'Nunito', system-ui, sans-serif"
DISP="'Bricolage Grotesque', sans-serif"
def page(path,title,inner,w=390,h=844,bg=CREAM):
    html=f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?{FONTS}&display=swap" rel="stylesheet">
<style>
body{{margin:0}}
a{{color:inherit}}
.d{{font-family:{DISP};font-variation-settings:'opsz' 96}}
</style>
</helmet>
<div style="width: {w}px; height: {h}px; position: relative; overflow: hidden; background: {bg}; font-family: {BODY}; color: {INK}">
{inner}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''
    open(path,'w').write(html)
