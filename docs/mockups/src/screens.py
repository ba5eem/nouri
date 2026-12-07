from lib import *
OUT='./'  # output folder for the generated .dc.html boards
BREAKFAST=[('grain',2),('fruit',1),('other',.25)]
SNACK=[('dairy',.75)]
LUNCH=[('protein',1.4),('grain',1.5)]

def svg(w,h,inner,style=''):
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="position:absolute;left:0;top:0;{style}" aria-hidden="true">{inner}</svg>'

def header(kicker,title,top=58):
    return f'''<div style="position:absolute;top:{top}px;left:24px;right:24px">
<div style="font-size:15px;font-weight:600;color:{INK2}">{kicker}</div>
<div class="d" style="font-size:32px;font-weight:800;letter-spacing:-0.025em;line-height:1.08;margin-top:2px">{title}</div></div>'''

# ---------- 1. Today, new user (breakfast, 8:02) ----------
def today_new():
    bg=hills(560,'#F2D88F',amp=30)
    cx,cy,R=195,338,148
    p,_=plate(cx,cy,R,[],seed=1)
    gl=''
    for i in range(6):
        a=math.radians(-90+i*60); x=cx+R*0.62*math.cos(a); y=cy+R*0.62*math.sin(a)
        if i==0:
            gl+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="31" fill="none" stroke="#F2D88F" stroke-width="2" stroke-dasharray="3 6"/>'
            gl+=mglyph(i,x,y,21)
        else:
            gl+=mglyph(i,x,y,15,fill=mix(SURF,MEALS[i][2],.55))
    centre=f'<text x="{cx}" y="{cy-4}" text-anchor="middle" font-family="Bricolage Grotesque" font-weight="700" font-size="19" fill="{INK}">Today’s plate</text><text x="{cx}" y="{cy+18}" text-anchor="middle" font-family="Nunito,ui-rounded" font-weight="600" font-size="14" fill="{INK2}">fills up as you eat</text>'
    pipg=pip(318,452,30,'asleep')+f'<text x="346" y="420" font-family="Nunito" font-weight="800" font-size="15" fill="{INK2}">z</text><text x="356" y="406" font-family="Nunito" font-weight="800" font-size="11" fill="{INK2}">z</text>'
    inner=svg(390,844,bg+p+gl+centre+pipg)
    inner+=header('Monday, 8:02','Good morning')
    inner+=f'''<a href="#" style="position:absolute;top:552px;left:20px;min-height:36px;padding:0 12px 0 10px;border-radius:18px;background:{mix(CREAM,'#F2D88F',.55)};display:flex;align-items:center;gap:6px;text-decoration:none;font-size:14px;font-weight:700;color:#5B4710">Breakfast {ic('chev','#5B4710',16,2.4)}</a>'''
    inner+=addbutton(598,'Add breakfast',0)
    inner+=f'<div style="position:absolute;top:678px;left:0;right:0;text-align:center;font-size:15px;font-weight:600;color:{INK2}">Snap it, search it, or just describe it.</div>'
    inner+=tabbar(0)
    page(OUT+'S1-Today-New.dc.html','Today — new user',inner)

# ---------- 2. Today, returning (12:41 lunch) ----------
def meal_row(top):
    rows=[(0,'Breakfast','Oatmeal, banana & honey'),(1,'Snack','Flat white')]
    s=''
    x=20
    for i,lab,food in rows:
        k,l,c,ink,gl=MEALS[i]
        g=f'<svg width="22" height="22" viewBox="0 0 22 22" aria-hidden="true"><path d="{shape(gl,11,11,9)}" fill="{c}"/></svg>'
        s+=f'<a href="#" style="flex:none;min-height:52px;padding:6px 16px 6px 10px;border-radius:26px;background:{SURF};display:flex;align-items:center;gap:10px;text-decoration:none;box-shadow:0 1px 2px rgba(32,32,32,.05)">{g}<span style="display:flex;flex-direction:column;line-height:1.2"><span style="font-size:12px;font-weight:700;color:{INK2}">{lab}</span><span style="font-size:15px;font-weight:700">{food}</span></span></a>'
    return f'<div style="position:absolute;top:{top}px;left:20px;right:0;display:flex;gap:8px;overflow:hidden">{s}</div>'
def chip(label,groups,slab='#E4DAC6',bg=SURF):
    icons=''.join(f'<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true" style="margin-right:-6px"><path d="{shape(G[g]["shape"],10,10,8.5,seed=5)}" fill="{G[g]["fill"]}"/></svg>' for g in groups)
    return f'''<a href="#" style="position:relative;flex:none;display:block;text-decoration:none;padding-bottom:4px"><span style="position:absolute;left:0;right:0;top:4px;bottom:0;border-radius:22px;background:{slab}"></span><span style="position:relative;min-height:44px;padding:0 16px 0 12px;border-radius:22px;background:{bg};display:flex;align-items:center;gap:12px;font-size:15px;font-weight:700"><span style="display:flex">{icons}</span>{label}</span></a>'''
def today_returning():
    bg=hills(500,'#89B7C2',amp=26)
    cx,cy,R=195,300,128
    p,_=plate(cx,cy,R,BREAKFAST+SNACK,seed=4)
    pipg=pip(312,404,28,'content',look=(-2,0))
    inner=svg(390,844,bg+p+pipg)
    inner+=header('Monday, 12:41','Good afternoon')
    inner+=meal_row(448)
    inner+=f'<div style="position:absolute;top:524px;left:24px;font-size:14px;font-weight:700;color:{INK2}">Usual for lunch</div>'
    inner+=f'<div style="position:absolute;top:548px;left:20px;right:0;display:flex;gap:8px;overflow:hidden">{chip("Chicken adobo &amp; rice",["protein","grain"])}{chip("Mango &amp; yogurt",["fruit","dairy"])}</div>'
    inner+=addbutton(626,'Add lunch',2)
    inner+=tabbar(0)
    page(OUT+'S2-Today-Returning.dc.html','Today — returning',inner)

# ---------- 3. Logging: search sheet ----------
def log_search():
    under=svg(390,844,hills(500,'#89B7C2')+plate(195,300,128,BREAKFAST+SNACK,seed=4)[0])
    dim='<div style="position:absolute;inset:0;background:rgba(32,32,32,.28)"></div>'
    sheet_bg=f'background:radial-gradient(140% 70% at 30% 108%, {mix(SURF,"#89B7C2",.30)} 0%, {mix(SURF,"#89B7C2",.10)} 45%, {SURF} 75%)'
    meals=''
    for i,(k,l,c,ink,gl) in enumerate(MEALS):
        sel=(i==2)
        g=f'<svg width="18" height="18" viewBox="0 0 18 18" aria-hidden="true"><path d="{shape(gl,9,9,7.5)}" fill="{ink if sel else c}"/></svg>'
        short={'Morning snack':'Morning','Afternoon snack':'Afternoon','Evening snack':'Evening'}.get(l,l)
        meals+=f'<a href="#" style="flex:none;min-height:40px;padding:0 14px 0 10px;border-radius:20px;background:{c if sel else "rgba(32,32,32,.05)"};display:flex;align-items:center;gap:7px;text-decoration:none;font-size:14px;font-weight:700;color:{ink if sel else INK2}">{g}{short}</a>'
    recents=[('Steamed white rice','1 cup','grain'),('Banana','medium','fruit'),('Fried egg','1 large','protein'),('Pandesal','1 roll','grain'),('Ripe mango','1 cup, sliced','fruit')]
    rows=''
    for n,por,g in recents:
        rows+=f'''<a href="#" style="display:flex;align-items:center;gap:14px;min-height:56px;text-decoration:none;border-bottom:1px solid rgba(32,32,32,.06)"><svg width="30" height="30" viewBox="0 0 30 30" aria-hidden="true"><path d="{shape(G[g]["shape"],15,15,12.5,seed=9)}" fill="{G[g]["fill"]}"/></svg><span style="flex:1;display:flex;flex-direction:column;line-height:1.25"><span style="font-size:16px;font-weight:700">{n}</span><span style="font-size:13px;font-weight:600;color:{INK2}">{por}</span></span><span style="width:36px;height:36px;border-radius:18px;background:rgba(32,32,32,.06);display:flex;align-items:center;justify-content:center">{ic('plus',INK,18,2.4)}</span></a>'''
    inner=under+dim
    inner+=f'''<div style="position:absolute;top:64px;left:0;right:0;bottom:0;border-radius:32px 32px 0 0;{sheet_bg}">
<div style="width:40px;height:5px;border-radius:3px;background:rgba(32,32,32,.18);margin:8px auto 0"></div>
<div style="padding:14px 20px 0">
 <div class="d" style="font-size:28px;font-weight:800;letter-spacing:-0.02em">What’s for lunch?</div>
 <div style="display:flex;gap:6px;margin-top:12px;overflow:hidden;margin-right:-20px">{meals}</div>
 <div style="display:flex;gap:10px;margin-top:16px">
  <div style="flex:1;height:52px;border-radius:26px;background:#FFFFFF;box-shadow:inset 0 0 0 1.5px rgba(32,32,32,.08);display:flex;align-items:center;gap:10px;padding:0 16px;font-size:16px;font-weight:600;color:{INK2}">{ic('search',INK2,20,2.2)}Search or describe a food</div>
  <a href="#" aria-label="Snap a photo" style="width:52px;height:52px;border-radius:26px;background:{INK};display:flex;align-items:center;justify-content:center">{ic('cam',CREAM,22,2)}</a>
 </div>
 <div style="margin-top:20px;font-size:14px;font-weight:700;color:{INK2}">Usual for lunch</div>
 <div style="display:flex;gap:8px;margin-top:8px;overflow:hidden;margin-right:-20px">{chip("Chicken adobo &amp; rice",["protein","grain"],bg="#FFFFFF")}{chip("Mango &amp; yogurt",["fruit","dairy"],bg="#FFFFFF")}</div>
 <div style="margin-top:18px;font-size:14px;font-weight:700;color:{INK2}">Recent</div>
 <div style="margin-top:2px">{rows}</div>
</div></div>'''
    page(OUT+'S3-Log-Search.dc.html','Logging — search',inner)

# ---------- 4. Logging: portion ----------
def log_portion():
    under='<div style="position:absolute;inset:0;background:rgba(32,32,32,.28)"></div>'
    big=gshape('fruit',195,282,92,rot=8,seed=21)
    ghost=f'<path d="{shape("blossom",195,282,104,8,seed=21)}" fill="none" stroke="#E37083" stroke-width="2" stroke-dasharray="2 7" opacity=".6"/>'
    halo=f'<circle cx="195" cy="282" r="122" fill="{mix(SURF,"#F296BD",.18)}"/>'
    pipg=pip(312,350,24,'content',look=(-3,-2))
    art=svg(390,844,halo+ghost+big+pipg)
    opts=[('Small','101 g',False),('Medium','118 g',True),('Large','136 g',False),('1 cup sliced','150 g',False)]
    o=''
    for n,gr,sel in opts:
        if sel:
            o+=f'<a href="#" style="position:relative;flex:none;display:block;padding-bottom:5px;text-decoration:none"><span style="position:absolute;left:0;right:0;top:5px;bottom:0;border-radius:24px;background:#D93D57"></span><span style="position:relative;min-height:62px;min-width:96px;padding:0 16px;border-radius:24px;background:#E37083;color:#FFFFFF;display:flex;flex-direction:column;align-items:center;justify-content:center;line-height:1.2"><b style="font-size:16px">{n}</b><span style="font-size:13px;font-weight:700;opacity:.95">{gr}</span></span></a>'
        else:
            o+=f'<a href="#" style="flex:none;min-height:62px;min-width:88px;padding:0 16px;border-radius:24px;background:#FFFFFF;box-shadow:inset 0 0 0 1.5px rgba(32,32,32,.07);display:flex;flex-direction:column;align-items:center;justify-content:center;line-height:1.2;text-decoration:none"><b style="font-size:16px">{n}</b><span style="font-size:13px;font-weight:600;color:{INK2}">{gr}</span></a>'
    inner=under+f'''<div style="position:absolute;top:64px;left:0;right:0;bottom:0;border-radius:32px 32px 0 0;background:{SURF}">
<div style="width:40px;height:5px;border-radius:3px;background:rgba(32,32,32,.18);margin:8px auto 0"></div>
<a href="#" aria-label="Back" style="position:absolute;top:22px;left:14px;width:44px;height:44px;display:flex;align-items:center;justify-content:center">{ic('back',INK,22,2.4)}</a>
<div style="position:absolute;top:30px;left:0;right:0;text-align:center;font-size:14px;font-weight:700;color:#831745">Lunch</div></div>'''
    inner+=art
    inner+=f'''<div style="position:absolute;top:420px;left:0;right:0;text-align:center"><div class="d" style="font-size:32px;font-weight:800;letter-spacing:-0.02em">Banana</div><div style="font-size:15px;font-weight:700;color:#831745;margin-top:2px">Fruit</div></div>
<div style="position:absolute;top:510px;left:24px;font-size:14px;font-weight:700;color:{INK2}">How much?</div>
<div style="position:absolute;top:536px;left:20px;right:0;display:flex;gap:8px;overflow:hidden">{o}</div>
<div style="position:absolute;top:624px;left:20px;right:20px;display:flex;align-items:center;justify-content:space-between"><span style="font-size:16px;font-weight:700">How many?</span><span style="display:flex;align-items:center;gap:4px;background:#FFFFFF;border-radius:24px;box-shadow:inset 0 0 0 1.5px rgba(32,32,32,.07)"><a href="#" aria-label="Fewer" style="width:48px;height:48px;display:flex;align-items:center;justify-content:center;text-decoration:none;font-size:22px;font-weight:700">−</a><b style="font-size:18px;min-width:20px;text-align:center">1</b><a href="#" aria-label="More" style="width:48px;height:48px;display:flex;align-items:center;justify-content:center;text-decoration:none;font-size:22px;font-weight:700">+</a></span></div>'''
    inner+=f'''<div style="position:absolute;top:727px;left:20px;right:20px;height:60px;border-radius:30px;background:#000"></div><a href="#" style="position:absolute;top:722px;left:20px;right:20px;height:60px;border-radius:30px;background:{INK};color:{CREAM};display:flex;align-items:center;justify-content:center;text-decoration:none;font-size:18px;font-weight:700">Add to lunch</a>'''
    page(OUT+'S4-Log-Portion.dc.html','Logging — portion',inner)

# ---------- 5. Celebration ----------
def celebrate():
    bg=hills(500,'#89B7C2',amp=26)
    cx,cy,R=195,318,140
    glow=f'<defs><radialGradient id="gl"><stop offset="55%" stop-color="#FFCB7C" stop-opacity=".55"/><stop offset="75%" stop-color="#99B7F5" stop-opacity=".28"/><stop offset="100%" stop-color="#99B7F5" stop-opacity="0"/></radialGradient></defs><circle cx="{cx}" cy="{cy}" r="{R+70}" fill="url(#gl)"/>'
    p,placed=plate(cx,cy,R,BREAKFAST+SNACK+LUNCH,seed=6)
    rng=random.Random(5); burst=''
    for k in range(14):
        a=math.radians(k*360/14+rng.uniform(-8,8)); d=R+rng.uniform(18,46)
        g=['protein','grain'][k%2]
        burst+=gshape(['protein','grain','fruit','dairy'][k%4] if k%3 else g,cx+d*math.cos(a),cy+d*math.sin(a),rng.uniform(5,10),rot=rng.uniform(0,90),seed=k)
    trail=f'<path d="M120 150 Q150 190 165 250" fill="none" stroke="#99B7F5" stroke-width="3" stroke-linecap="round" stroke-dasharray="1 9"/><path d="M280 140 Q250 190 235 255" fill="none" stroke="#FFCB7C" stroke-width="3" stroke-linecap="round" stroke-dasharray="1 9"/>'
    pipg=pip(322,440,32,'delighted')
    inner=svg(390,844,bg+glow+burst+p+trail+pipg)
    inner+=f'''<div style="position:absolute;top:58px;left:24px;right:24px;text-align:center"><div style="font-size:15px;font-weight:600;color:{INK2}">Lunch · 12:52</div></div>
<div style="position:absolute;top:520px;left:24px;right:24px;text-align:center"><div class="d" style="font-size:30px;font-weight:800;letter-spacing:-0.02em;line-height:1.1">Lunch — logged.</div><div style="font-size:17px;font-weight:600;color:{INK2};margin-top:6px">Chicken adobo &amp; rice. That looked good.</div></div>
<a href="#" style="position:absolute;top:612px;left:50%;transform:translateX(-50%);min-height:44px;padding:0 16px;border-radius:22px;background:rgba(32,32,32,.06);display:flex;align-items:center;gap:8px;text-decoration:none;font-size:15px;font-weight:700">{ic('undo',INK,18,2.2)}Undo</a>'''
    inner+=tabbar(0)
    page(OUT+'S5-Celebrate.dc.html','Meal logged',inner)

# ---------- 6. Diary ----------
def diary():
    tint=mix(CREAM,'#FFCB7C',.10)
    days=[('Tu',2,[('grain',1.5),('veg',1),('protein',1),('fruit',.6)]),('We',3,[('veg',1.4),('protein',1),('dairy',.6)]),('Th',4,[('grain',1.2),('fruit',1),('protein',.8),('veg',.5)]),('Fr',5,[('protein',1.2),('grain',1.2),('other',.4)]),('Sa',6,[('fruit',1.2),('dairy',1),('grain',1),('veg',.8)]),('Su',7,[('veg',1),('grain',1),('protein',1),('fruit',.5)]),('Mo',8,BREAKFAST+SNACK+LUNCH)]
    strip=''
    for i,(d,n,items) in enumerate(days):
        x=34+i*53.5; y=170
        sel=(i==6)
        pp,_=plate(x,y,22,items,seed=n,shadow=False,rim=False)
        if sel: strip+=f'<circle cx="{x}" cy="{y}" r="27" fill="none" stroke="{INK}" stroke-width="2"/>'
        strip+=pp+f'<text x="{x}" y="{y+44}" text-anchor="middle" font-family="Nunito,ui-rounded" font-size="12" font-weight="{800 if sel else 600}" fill="{INK if sel else INK2}">{d} {n}</text>'
    bigp,_=plate(195,338,100,BREAKFAST+SNACK+LUNCH,seed=6)
    pipg=pip(282,412,20,'content')
    art=svg(390,844,strip+bigp+pipg)
    meals=[(0,'8:10','Oatmeal, banana &amp; honey'),(1,'10:30','Flat white'),(2,'12:52','Chicken adobo &amp; rice')]
    rows=''
    for i,t,f in meals:
        k,l,c,ink,gl=MEALS[i]
        rows+=f'''<a href="#" style="display:flex;align-items:center;gap:14px;min-height:58px;text-decoration:none;border-bottom:1px solid rgba(32,32,32,.06)"><svg width="30" height="30" viewBox="0 0 30 30" aria-hidden="true"><path d="{shape(gl,15,15,12)}" fill="{c}"/></svg><span style="flex:1;display:flex;flex-direction:column;line-height:1.25"><span style="font-size:13px;font-weight:700;color:{INK2}">{l} · {t}</span><span style="font-size:16px;font-weight:700">{f}</span></span></a>'''
    inner=art+f'''<div style="position:absolute;top:58px;left:24px;right:24px;display:flex;justify-content:space-between;align-items:flex-end"><span><span style="display:block;font-size:15px;font-weight:600;color:{INK2}">December</span><span class="d" style="display:block;font-size:32px;font-weight:800;letter-spacing:-0.025em;line-height:1.08">Diary</span></span><a href="#" style="min-height:40px;padding:0 14px;border-radius:20px;background:rgba(32,32,32,.06);display:flex;align-items:center;text-decoration:none;font-size:14px;font-weight:700">Month</a></div>
<div style="position:absolute;top:456px;left:24px;right:24px;display:flex;justify-content:space-between;align-items:baseline"><span class="d" style="font-size:22px;font-weight:700;letter-spacing:-0.01em">Monday</span><span style="font-size:14px;font-weight:600;color:{INK2}">3 meals so far</span></div>
<div style="position:absolute;top:494px;left:24px;right:24px">{rows}</div>'''
    inner+=tabbar(1)
    page(OUT+'S6-Diary.dc.html','Diary',inner,bg=tint)

# ---------- 7. Insights ----------
def wavy_sector(cx,cy,r0,r1,a0,a1,amp,waves,fill):
    pts=[];N=60
    for i in range(N+1):
        a=a0+(a1-a0)*i/N
        rr=r1+amp*math.sin((a-a0)/(a1-a0)*waves*2*math.pi)
        pts.append((cx+rr*math.cos(a),cy+rr*math.sin(a)))
    inner=[(cx+r0*math.cos(a1-(a1-a0)*i/20),cy+r0*math.sin(a1-(a1-a0)*i/20)) for i in range(21)]
    d='M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts+inner)+'Z'
    return f'<path d="{d}" fill="{fill}"/>'
def insights():
    cx,cy=158,272; R=108; r0=24; gap=math.radians(2.2)
    # MyPlate-like proportions: veg 30, grains 30, protein 20, fruit 20 ; dairy as separate circle
    segs=[('veg',.30,0/2.5),('grain',.30,2/6),('protein',.20,.5/5.5),('fruit',.20,1/2)]
    s=f'<circle cx="{cx}" cy="{cy+6}" r="{R+10}" fill="#202020" opacity=".05"/><circle cx="{cx}" cy="{cy}" r="{R+10}" fill="{SURF}"/>'
    a=-math.pi/2
    for g,share,prog in segs:
        a0=a+gap/2; a1=a+share*2*math.pi-gap/2
        s+=wavy_sector(cx,cy,r0,R,a0,a1,0,1,G[g]['light'] if g!='grain' else '#FBE7C2')
        rf=r0+(R-r0)*max(prog,0.0)
        if prog>0.02:
            amp=0 if prog>=0.95 else 3.2
            s+=wavy_sector(cx,cy,r0,rf,a0,a1,amp,max(2,int(share*12)),G[g]['fill'])
        a+=share*2*math.pi
    # dairy cup
    dx,dy,dr=330,214,36
    s+=f'<circle cx="{dx}" cy="{dy+4}" r="{dr+6}" fill="#202020" opacity=".05"/><circle cx="{dx}" cy="{dy}" r="{dr+6}" fill="{SURF}"/><circle cx="{dx}" cy="{dy}" r="{dr}" fill="{G["dairy"]["light"]}"/>'
    s+=f'<clipPath id="dc"><circle cx="{dx}" cy="{dy}" r="{dr}"/></clipPath><g clip-path="url(#dc)">'+wavy_band(dx,dy,dr,.25)+'</g>'
    leg=[('fruit','Fruit','1 of 2 cup-eq.'),('veg','Vegetables','0 of 2½ cup-eq.'),('grain','Grains','2 of 6 oz-eq.'),('protein','Protein','½ of 5½ oz-eq.'),('dairy','Dairy','¾ of 3 cup-eq.')]
    rows=''
    for g,n,v in leg:
        rows+=f'<div style="display:flex;align-items:center;gap:10px;min-height:30px"><svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><path d="{shape(G[g]["shape"],10,10,8.5,seed=2)}" fill="{G[g]["fill"]}"/></svg><span style="flex:1;font-size:15px;font-weight:700">{n}</span><span style="font-size:14px;font-weight:600;color:{INK2};font-variant-numeric:tabular-nums">{v}</span></div>'
    art=svg(390,844,s)
    inner=art+f'''<div style="position:absolute;top:58px;left:24px;right:24px"><div style="font-size:15px;font-weight:600;color:{INK2}">For when you feel like nerding out</div><div class="d" style="font-size:30px;font-weight:800;letter-spacing:-0.025em;line-height:1.08;margin-top:2px">The science behind<br>your plate</div></div>
<div style="position:absolute;top:262px;left:297px;width:66px;text-align:center;font-size:12px;font-weight:700;color:{G["dairy"]["ink"]}">Dairy</div>
<div style="position:absolute;top:402px;left:24px;right:24px">{rows}</div>
<div style="position:absolute;top:562px;left:20px;right:20px;border-radius:24px;background:{SURF};padding:14px 16px">
 <div style="display:flex;justify-content:space-between;align-items:baseline"><span style="font-size:15px;font-weight:700">Energy today</span><span style="font-size:14px;font-weight:600;color:{INK2};font-variant-numeric:tabular-nums"><b style="color:{INK}">465</b> of about 2,000 cal</span></div>
 <div style="position:relative;height:16px;margin-top:12px;border-radius:8px;background:#EFE8DA"><div style="position:absolute;left:84%;width:16%;top:0;bottom:0;border-radius:8px;background:{mix(CREAM,"#A8BF8A",.55)}"></div><div style="position:absolute;left:23%;top:-3px;width:22px;height:22px;margin-left:-11px;border-radius:11px;background:{INK};box-shadow:0 0 0 3px {SURF}"></div></div>
 <div style="display:flex;justify-content:space-between;margin-top:8px;font-size:12px;font-weight:600;color:{INK2}"><span>So far</span><span>Your estimated need (DRI)</span></div>
</div>
<div style="position:absolute;top:680px;left:24px;right:24px;font-size:13px;font-weight:600;color:{INK2};line-height:1.4">Based on USDA MyPlate and your profile. Sat. fat 4 of 22 g · added sugar 17 of 50 g.</div>'''
    inner+=tabbar(2)
    page(OUT+'S7-Insights.dc.html','Insights',inner)
def wavy_band(cx,cy,r,prog):
    top=cy+r-2*r*prog
    pts=[(cx-r+2*r*i/40, top+2.4*math.sin(i/40*3*2*math.pi)) for i in range(41)]
    d='M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)+f' L{cx+r} {cy+r} L{cx-r} {cy+r}Z'
    return f'<path d="{d}" fill="{G["dairy"]["fill"]}"/>'

# ---------- 0. Identity board ----------
def identity():
    W,H=1200,1000
    s=''
    # shapes row
    for i,g in enumerate(G):
        x=110+i*180
        s+=gshape(g,x,210,62,seed=i+1)
    # meal glyph row
    for i in range(6):
        x=110+i*180
        s+=mglyph(i,x,420,30)
    # pip row
    for i,m in enumerate(['asleep','calm','content','delighted']):
        s+=pip(110+i*150,640,48,m)
    # add button morph
    for i,mi in enumerate([0,2,4]):
        x=720; y=575+i*84
        s+=f'<rect x="{x}" y="{y+5}" width="400" height="60" rx="30" fill="#000"/><rect x="{x}" y="{y}" width="400" height="60" rx="30" fill="{INK}"/><path d="{shape(MEALS[mi][4],x+36,y+30,13)}" fill="{MEALS[mi][2]}"/><text x="{x+62}" y="{y+37}" font-family="Nunito,ui-rounded" font-weight="700" font-size="18" fill="{CREAM}">Add {MEALS[mi][1].lower()}</text><line x1="{x+326}" y1="{y+16}" x2="{x+326}" y2="{y+44}" stroke="{CREAM}" stroke-opacity=".22"/>'
    art=svg(W,H,s)
    labels=''.join(f'<div style="position:absolute;top:290px;left:{110+i*180-80}px;width:160px;text-align:center"><div style="font-size:16px;font-weight:800">{G[g]["shape"].capitalize()}</div><div style="font-size:14px;font-weight:700;color:{G[g]["ink"]}">{G[g]["name"]}</div></div>' for i,g in enumerate(G))
    mlabels=''.join(f'<div style="position:absolute;top:464px;left:{110+i*180-80}px;width:160px;text-align:center;font-size:14px;font-weight:700;color:{MEALS[i][3]}">{MEALS[i][1]}</div>' for i in range(6))
    plabels=''.join(f'<div style="position:absolute;top:700px;left:{110+i*150-60}px;width:120px;text-align:center;font-size:14px;font-weight:700;color:{INK2}">{m}</div>' for i,m in enumerate(['Asleep','Calm','Content','Delighted']))
    sw=[('Cream','#F7F2E6'),('Butter','#F2D88F'),('Sunshine','#FFCB7C'),('Papaya','#FFB876'),('Tangerine','#F5793B'),('Blush','#F296BD'),('Raspberry','#E37083'),('Lavender','#D5C6E7'),('Periwinkle','#99B7F5'),('Spring sky','#89B7C2'),('Meadow','#A8BF8A'),('Forest','#267F53'),('Soft black','#202020')]
    swh=''.join(f'<div style="flex:1;display:flex;flex-direction:column;gap:6px"><div style="height:56px;border-radius:18px;background:{h};box-shadow:inset 0 0 0 1px rgba(32,32,32,.08)"></div><div style="font-size:12px;font-weight:700">{n}</div><div style="font-size:11px;font-weight:600;color:{INK2}">{h}</div></div>' for n,h in sw)
    inner=art+f'''<div style="position:absolute;top:40px;left:48px;right:48px;display:flex;justify-content:space-between;align-items:flex-end"><div><div style="font-size:16px;font-weight:700;color:{INK2}">Portion Size · visual identity</div><div class="d" style="font-size:44px;font-weight:800;letter-spacing:-0.03em;line-height:1.05">Every meal is a shape.<br>Every day is a still life.</div></div><div style="text-align:right;font-size:14px;font-weight:600;color:{INK2};line-height:1.5">Display: Bricolage Grotesque<br>UI: SF Pro Rounded<br>For the love of food.</div></div>
<div style="position:absolute;top:128px;left:48px;font-size:13px;font-weight:800;letter-spacing:.08em;color:{INK2}">FOOD-GROUP SHAPES · one formula: points · inner ratio · rounding</div>{labels}
<div style="position:absolute;top:356px;left:48px;font-size:13px;font-weight:800;letter-spacing:.08em;color:{INK2}">MEAL GLYPHS · the Add button and the day’s ambient color follow the current meal</div>{mlabels}
<div style="position:absolute;top:548px;left:48px;font-size:13px;font-weight:800;letter-spacing:.08em;color:{INK2}">PIP · calm to delighted, never sad</div>{plabels}
<div style="position:absolute;top:548px;left:720px;font-size:13px;font-weight:800;letter-spacing:.08em;color:{INK2}">THE ONE PRIMARY ACTION · morphs by meal</div>
<div style="position:absolute;top:800px;left:48px;right:48px;font-size:13px;font-weight:800;letter-spacing:.08em;color:{INK2}">PALETTE · each color has a same-hue ink for text (≥ 4.5 : 1)</div>
<div style="position:absolute;top:828px;left:48px;right:48px;display:flex;gap:10px">{swh}</div>'''
    page(OUT+'S0-Identity.dc.html','Identity',inner,w=W,h=H)

for f in [identity,today_new,today_returning,log_search,log_portion,celebrate,diary,insights]: f()
print('ok')
