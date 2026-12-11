"""Prints the SVG symbols for the food shapes (docs/DESIGN.md shape grammar). Output: symbols.svg.
Clover and Puff were later redrawn from circles directly in symbols.svg."""
import math
def star(n, inner, rounding, rot=-90, R=48, c=50):
    pts=[]
    for i in range(2*n):
        r = R if i%2==0 else R*inner
        a = math.radians(rot + i*180/n)
        pts.append((c+r*math.cos(a), c+r*math.sin(a)))
    t = max(0.02, rounding*0.5)
    segs=[]
    m=len(pts)
    for i,v in enumerate(pts):
        p=pts[i-1]; q=pts[(i+1)%m]
        a=(v[0]+(p[0]-v[0])*t, v[1]+(p[1]-v[1])*t)
        b=(v[0]+(q[0]-v[0])*t, v[1]+(q[1]-v[1])*t)
        segs.append((a,v,b))
    f=lambda x:f"{x[0]:.1f} {x[1]:.1f}"
    d=f"M{f(segs[0][0])}Q{f(segs[0][1])} {f(segs[0][2])}"
    for a,v,b in segs[1:]:
        d+=f"L{f(a)}Q{f(v)} {f(b)}"
    return d+"Z"
S={
 'blossom':star(6,.72,.55),
 'clover':star(4,.55,1.0,rot=-45),
 'sunny':star(12,.86,.35),
 'pebble':star(3,.80,.9,R=52,c=52) ,
 'puff':star(8,.88,1.0),
 'drop':"M50 6C64 26 84 46 84 64A34 34 0 0 1 16 64C16 46 36 26 50 6Z",
 'twinkle':star(4,.38,.5),
 'rim':star(16,.9,.6),
}
out=[]
for k,d in S.items():
    out.append(f'<symbol id="{k}" viewBox="0 0 100 100"><path d="{d}"/></symbol>')
out.append('<symbol id="pip" viewBox="0 0 100 100"><path d="%s" fill="#FFCB7C"/><circle cx="39" cy="47" r="4" fill="#825107"/><circle cx="61" cy="47" r="4" fill="#825107"/><path d="M42 59Q50 66 58 59" fill="none" stroke="#825107" stroke-width="3.5" stroke-linecap="round"/><circle cx="31" cy="57" r="5" fill="#F296BD" opacity=".55"/><circle cx="69" cy="57" r="5" fill="#F296BD" opacity=".55"/></symbol>' % S['puff'])
out.append('<symbol id="arch" viewBox="0 0 100 100"><path d="M22 82V52A28 28 0 0 1 78 52V82Z"/></symbol>')
out.append('<symbol id="moon" viewBox="0 0 100 100"><path d="M62 12A40 40 0 1 0 88 66A32 32 0 1 1 62 12Z"/></symbol>')
out.append('<symbol id="sun" viewBox="0 0 100 100"><path d="%s" opacity=".45"/><circle cx="50" cy="50" r="30"/></symbol>' % S['rim'])
print("\n".join(out))
