# ऐप का चिह्न-फ़ॉन्ट (OPrepSymbols) बनाता है। app/ से चलाएँ: python3 ../tools/make_symbol_font.py
from fontTools.ttLib import TTFont
from fontTools import subset
import glob,os
src='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
have=set(TTFont(src).getBestCmap())
own=set(TTFont('assets/fonts/Mukta-Regular.ttf').getBestCmap())&set(TTFont('assets/fonts/SpaceGrotesk-Variable.ttf').getBestCmap())
R=[(0x370,0x3ff),(0x1d2c,0x1d6a),(0x1d9c,0x1dbf),(0x2070,0x209c),(0x2150,0x215e),(0x2190,0x21ff),(0x2200,0x22ff),(0x27c2,0x27c2),(0x27e8,0x27ef),(0x27f5,0x27ff),(0x2460,0x2473),(0x2500,0x257f),(0x25a0,0x25ff),(0x2a7d,0x2a7e),(0x2320,0x2321)]
X=[0x2011,0x2c7c,0x305,0x2b0,0x2b3,0x2e2,0x2e3,0x2b2,0x2b7,0x2b8,0x2e1,0x223c,0x22c5,0x231f,0x2304]
EMO={0x2194,0x2195,0x2196,0x2197,0x2198,0x2199,0x21a9,0x21aa,0x25aa,0x25ab,0x25b6,0x25c0,0x25fb,0x25fc,0x25fd,0x25fe}
u={c for a,b in R for c in range(a,b+1)}|set(X)
u=(u&have)-EMO-own
o=subset.Options();o.layout_features=[];o.hinting=False;o.name_IDs=['*'];o.notdef_outline=True
f=TTFont(src);s=subset.Subsetter(o);s.populate(unicodes=u);s.subset(f)
for n in f['name'].names:
    if n.nameID in(1,3,4,6,16): n.string='OPrepSymbols'
f.save('assets/fonts/OPrepSymbols.ttf');print(len(u),os.path.getsize('assets/fonts/OPrepSymbols.ttf'))

f = TTFont('assets/fonts/OPrepSymbols.ttf')
for t in f['cmap'].tables:
    if t.isUnicode() and 0x22a5 in t.cmap:
        t.cmap[0x27c2] = t.cmap[0x22a5]  # ⟂ = ⊥ का ही चित्र
f.save('assets/fonts/OPrepSymbols.ttf')
