// ⚠ tools/plain_web.py का लिखा हुआ: हाथ से न बदलें।
// AI पाठ, Study Bot और माइंड मैप (WebView) का सादा लाइट रूप: पैकेज की फ़ाइलें अपरिवर्तित, यह CSS केवल लाइट में ऊपर से लगती है।

/// जिस नाप की पैकेज-फ़ाइल से यह बना (बदले तो औज़ार दोबारा चलाना है)
const kPlainWebSrc = <String, int>{
  'assets/ai_lesson/site/index.html': 75178,
  'assets/study_bot/site/index.html': 27528,
  'assets/mindmap/www/style.css': 63742,
};

const kPlainWebLesson = r'''
:root{--ink:#FFFFFF;--ink2:#FFFFFF;--ink3:#FFFFFF;--lime:#157A3C;--mute:#56657A;--paper:#17212F;--red:#C62828;--pur:#1457B8;--gold1:#1457B8;--gold2:#1457B8;--gold3:#1457B8;--s1:#FFFFFF;--s2:#FFFFFF;--ln:#D5DCE6;--cy:#1457B8;--gr:#157A3C;color-scheme:light}
body{background:#FFFFFF;color:#17212F}
header{background:#FFFFFF}
.logo{border-radius:8px;background:#157A3C;color:#FFFFFF}
.ttl span{color:#56657A}
#prog i{background:#FFFFFF}
#prog i.on{background:#157A3C}
#prog i.done{background:#157A3C}
#wrap{border-radius:8px;box-shadow:none;background:#FFFFFF}
#cap{color:#17212F}
nav{background:#FFFFFF;border-top:1px solid #D5DCE6}
.ib{border-radius:8px;background:#FFFFFF}
.ib svg{stroke:#17212F}
.ib:focus-visible,.ask:focus-visible,.btn:focus-visible{outline:3px solid #1457B8}
#pp{background:#157A3C}
#pp svg{stroke:#17212F;fill:#17212F}
#pp.pulse{animation:none}
.ask{border-radius:8px;background:#FFFFFF;color:#17212F}
.ask small{color:#56657A}
#mcq button{border-radius:8px;border:2px solid #D5DCE6;background:#FFFFFF;color:#17212F;box-shadow:none}
#mcq button.ok{background:#E6F4EB;border-color:#157A3C;box-shadow:none}
#mcq button.bad{background:#F3F6FA;border-color:#C62828;box-shadow:none}
#mcq p{color:#17212F;background:#FFFFFF}
.ov{background:#FFFFFF}
.card{background:#FFFFFF;border:1px solid #D5DCE6;border-radius:8px}
.card h1 em{color:#157A3C}
.card p{color:#56657A}
.card li{color:#17212F}
.card li b{background:#FFFFFF;color:#157A3C}
.btn{border-radius:8px;background:#157A3C;color:#FFFFFF}
.btn.sec{background:#FFFFFF;color:#17212F}
.load{color:#56657A}
#sheet{background:#FFFFFF;border-top:1px solid #D5DCE6;box-shadow:none}
.lim{color:#157A3C}
.lim.no{color:#C62828}
#qt{border-radius:8px;border:1px solid #D5DCE6;background:#FFFFFF;color:#17212F}
#qt:focus{outline:2px solid #1457B8}
#mic{border-radius:8px;background:#FFFFFF}
#mic svg{stroke:#17212F}
#mic.on{background:#C62828}
.sug button{border:1px solid #D5DCE6;border-radius:8px;color:#17212F}
.demo{color:#56657A}
.demo button{color:#56657A}
#err{color:#C62828}
#steps i{border-radius:8px;background:#FFFFFF;color:#56657A}
#steps i.on{background:#157A3C;color:#FFFFFF}
#steps i.done{background:#E6F4EB;color:#157A3C}
#dots:before{color:#56657A}
#dots i{border:2px solid #D5DCE6}
#dots i.on{background:#157A3C;border-color:#157A3C}
#gt{color:#157A3C}
#pd{border-radius:8px;background:#FFFFFF;color:#17212F;border:3px solid #157A3C}
#pd:empty:before{color:#56657A}
#pd.bad{border-color:#C62828}
#pad button{border-radius:8px;background:#FFFFFF}
#pad button[data-k=ok]{background:#157A3C;color:#FFFFFF}
#spd{color:#17212F}
#lvl .btn.sec small{color:#56657A}
#vsrc{color:#157A3C}
body{background:#FFFFFF}
header{background:#FFFFFF}
header:after{background:#1457B8}
.logo{border-radius:6px;background:#1457B8}
.ttl span{color:#56657A}
#steps i{border-radius:6px;background:#FFFFFF;color:#1457B8}
#steps i.on{background:#1457B8;color:#FFFFFF}
#steps i.done{background:#FFFFFF;color:#157A3C}
#dots i{border:2px solid #1457B8;background:#FFFFFF}
#dots i.on{background:#157A3C;border-color:#D5DCE6;box-shadow:none}
#trk{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
#trk .tl{color:#17212F}
#trkbar{background:#FFFFFF;border:1.5px solid #1457B8;border-radius:6px}
#trkfill{background:#FFFFFF;box-shadow:none}
#trkbar u{background:#FFFFFF}
#trk.low #trkfill{animation:none}
#trkn{color:#17212F}
#trkn small{color:#56657A}
#wrap{background:#E6EEFA;box-shadow:none}
.strip{background:#FFFFFF}
.strip:before{background:#1457B8}
.strip:after{background:#F3F6FA}
#lvlnow{color:#56657A}
#lvlnow b{color:#1457B8}
.gb{border-radius:6px;background:#1457B8;color:#FFFFFF}
.gb:before{border-radius:6px;background:#FFFFFF;box-shadow:none}
.gb:active:before{box-shadow:none}
.gb[disabled]{filter:none}
.gb.up{color:#17212F}
.gb.ok:not([disabled]):after{background:#F3F6FA;animation:none}
.gb.up:not([disabled]) i{animation:none}
.gb.dn:not([disabled]) i{animation:none}
nav{background:#FFFFFF}
nav:before{background:#1457B8}
.ib{border-radius:6px;background:#1457B8}
.ib:before{border-radius:6px;background:#FFFFFF;box-shadow:none}
#pp{background:#1457B8}
#pp:before{background:#FFFFFF}
#pp svg{stroke:#1457B8;fill:#1457B8}
#pp.pulse:before{animation:none}
#spd button{border-radius:6px;background:#1457B8;color:#FFFFFF}
#spd button:before{border-radius:6px;background:#FFFFFF;box-shadow:none}
#spd .mid small{color:#56657A}
#spv{color:#1457B8}
.ask{border-radius:6px;background:#E6EEFA;color:#17212F}
.ask:before{border-radius:6px;background:#1457B8;box-shadow:none}
.btn{border-radius:6px;background:#1457B8;color:#FFFFFF;box-shadow:none}
.btn.sec{background:#FFFFFF;color:#17212F;box-shadow:none}
#lvl .btn.sec small{color:#56657A}
#pad button{border-radius:6px;background:#FFFFFF;box-shadow:none;color:#17212F}
#pad button[data-k=ok]{background:#1457B8;box-shadow:none;color:#FFFFFF}
#start .card{border-radius:6px;background:#FFFFFF}
#start .card:before{background:#1457B8}
.hello .fr{border-radius:6px;background:#1457B8}
.hello video{border-radius:6px;background:#FFFFFF}
.hello .tag{background:#1457B8;color:#FFFFFF;border-radius:6px}
.hello .say{color:#17212F}
.hello .say b{color:#1457B8}
#fx .st{border-radius:6px}
#fx.ok .st{background:#157A3C;color:#FFFFFF}
#fx.bad .st{background:#C62828;color:#FFFFFF}
#fx.ok:before{background:transparent}
#fx.bad:before{box-shadow:none}
#fx .cf{background:#1457B8}
#cap.show{color:#1457B8}
.ttl span{color:#17212F}
#wrap{box-shadow:none}
#lvlnow{color:#17212F}
#spd .mid small{color:#17212F}
.ask{color:#17212F}
.ask:before{background:#1457B8!important;box-shadow:none!important}
.ask .hand{filter:none}
*,*::before,*::after{text-shadow:none!important;clip-path:none!important}
.gb:before,.ib:before,#spd button:before,.ask:before,.strip:after,.strip:before,nav:before,header:after,#start .card:before,.gb.ok:not([disabled]):after{display:none!important}
.gb{height:36px;padding:0 4px;font-size:13.5px;gap:3px;border-radius:6px}.gb span{transform:none}.gb.stack i{display:none}.gb.stack{height:36px}.gb.stack span{font-size:12px;line-height:1.05}
.gb.ok{font-size:13.5px;background:#157A3C;color:#fff}.gb.no{background:#C62828;color:#fff}.gb.up,.gb.dn{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}
.gb i,.gb.up:not([disabled]) i,.gb.dn:not([disabled]) i{animation:none!important}.gb[disabled]{filter:none;opacity:.45}
.ib,#spd button{background:#fff;box-shadow:inset 0 0 0 1px #B9C4D3;border-radius:6px}.ib{width:40px;height:36px}#spd button{height:32px;color:#17212F;padding:0}
.ib svg{stroke:#17212F}#pp{background:#1457B8;box-shadow:none}#pp svg{stroke:#fff;fill:#fff}#pp.pulse:before{animation:none}
.ask{height:36px;background:#1457B8;color:#fff;border-radius:6px;padding:0 10px}.ask .hand{font-size:18px;filter:none}
header{border-bottom:1px solid #D5DCE6}.logo{background:#1457B8;color:#fff}.ttl b{font-size:20px}.ttl span{font-size:14px}
#trkbar{height:8px;border-radius:4px}#trkbar u{display:none}#trk{--tc:#157A3C!important}#trk.low{--tc:#C62828!important}#trkfill{background:var(--tc)!important}#trk .tl svg{stroke:#56657A}
#dots i{transform:none;border-radius:50%}#dots i.on{animation:none}
#wrap{box-shadow:0 0 0 1px #D5DCE6;background:#fff}#board>rect{fill:#fff}
#hdr rect{fill:#1457B8}#hdr rect+rect{fill:#123F86}#hdr text{fill:#fff}
#board [fill="#C9F24D"],#board [fill="#FFF3A3"]{fill:#DBE7F8}#board [stroke="#C9F24D"]{stroke:#1457B8}#hdr text[fill]{fill:#fff}
#board [fill="#13A35B"]{fill:#157A3C}#board [stroke="#13A35B"]{stroke:#157A3C}#board [fill="#E0393E"]{fill:#C62828}#board [stroke="#E0393E"]{stroke:#C62828}
#board [fill="#F3F5EF"]{fill:#F3F6FA}#pen [fill="#C9F24D"]{fill:#1457B8}
.btn{min-height:40px;border-radius:6px;box-shadow:none}#lvl button,#start .card .btn{min-height:44px;padding:5px 12px}.btn:not(.sec) small{color:#fff}
.btn.sec{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}#lvl .btn.sec small{color:#56657A}
#start.ov{background:#F3F6FA}#start .card p[style]{color:#17212F!important}#end p[style]{color:#157A3C!important}
.hello .fr{background:#1457B8;border-radius:6px}.hello video{border-radius:5px;background:#F3F6FA}.hello .tag{border-radius:4px}
#fx.ok:before,#fx.bad:before,#fx .cf{display:none!important}#fx .st{border-radius:6px}#fx.ok .st,#fx.bad .st{color:#fff}
#pad button{box-shadow:inset 0 0 0 1px #B9C4D3;background:#fff;color:#17212F}#pad button[data-k=ok]{box-shadow:none;background:#1457B8;color:#fff}
.card li b{background:#E6EEFA;color:#1457B8}.sug button{border-radius:6px;min-height:32px}#mic svg{stroke:#1457B8}#mic.on svg{stroke:#fff}
''';

const kPlainWebBot = r'''
:root{--ink:#FFFFFF;--ink2:#FFFFFF;--ink3:#FFFFFF;--line:#D5DCE6;--line2:#D5DCE6;--gold1:#1457B8;--gold2:#1457B8;--gold3:#1457B8;--gold:#1457B8;--cyan:#1457B8;--green:#157A3C;--red:#C62828;--txt:#17212F;--mute:#56657A;--dim:#56657A;color-scheme:light}
html,body{background:#FFFFFF;color:#17212F}
#app{background:#FFFFFF;box-shadow:none}
header{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
.badge{border-radius:6px;background:#1457B8}
.badge span{color:#17212F}
.ttl small{color:#56657A}
#hStreak{color:#1457B8}
#hPts{color:#1457B8}
#langBtn{color:#1457B8;background:#E6EEFA;border-radius:6px}
#menuBtn{color:#17212F;background:#F3F6FA;border-radius:6px}
#load{background:#FFFFFF;color:#56657A}
#load i{background:#1457B8}
#goal{background:#FFFFFF;color:#56657A;border-bottom:1px solid #D5DCE6}
#goal .gb{background:#F3F6FA}
#chat{background:#FFFFFF}
.bub{background:#FFFFFF;border:1px solid #D5DCE6;box-shadow:none}
.bot .bub::before{border-color:transparent #D5DCE6 transparent transparent}
.me .bub{background:#E6EEFA;border-color:#D5DCE6;color:#17212F}
.me .bub::after{border-color:transparent transparent transparent #D5DCE6}
.meta{color:#56657A}
.me .meta{color:#1457B8}
.tick{color:#1457B8}
.dots i{background:#1457B8;animation:none}
.daysep span{color:#56657A;background:#FFFFFF;border-radius:6px}
.stats{border:1px solid #D5DCE6;background:#F3F6FA}
.stats div+div{border-left:1px solid #D5DCE6}
.stats b{color:#1457B8}
.stats small{color:#56657A}
.note{color:#56657A}
.crumb{color:#1457B8}
.main{color:#17212F}
.also{border-top:1px dashed #D5DCE6}
.also h5{color:#1457B8}
.also p{color:#17212F}
.also p::before{color:#1457B8}
.tag{background:#E6F4EB;color:#157A3C;border-radius:6px}
.tag.bk{background:#E6EEFA;color:#1457B8}
.tag.n{background:#E6EEFA;color:#1457B8}
.tag.o{background:#E6EEFA;color:#1457B8}
.trend{color:#1457B8}
.bm{color:#1457B8}
.bm.on{color:#1457B8}
.list p b{color:#1457B8}
.list p em{color:#56657A}
.cur{color:#17212F}
.hintBtn{color:#1457B8;background:#FFFFFF;border:1px dashed #D5DCE6;border-radius:6px}
.how{background:#FFFFFF;border:1px solid #D5DCE6;border-radius:6px}
.how h6{color:#1457B8}
.etags span{background:#F3F6FA;color:#56657A;border-radius:6px}
.pq{background:#F3F6FA;border-left:2px solid #1457B8}
.pq li{color:#17212F;background:#F3F6FA}
.pq li.ok{background:#E6F4EB;color:#157A3C}
.pq .lbl{color:#1457B8}
.reveal{color:#FFFFFF;background:#1457B8;border-radius:6px}
.chip{color:#17212F;background:#FFFFFF;border-radius:6px}
.chip.gold,.chip.sel{background:#1457B8;color:#FFFFFF}
.chip.ghost{background:#F3F6FA;color:#56657A}
.onbq .cnt{color:#1457B8}
.mcq .tagx{color:#1457B8}
.opt{background:#FFFFFF;border-radius:6px}
.opt b{background:#F3F6FA;color:#1457B8}
.opt.right{background:#E6F4EB;color:#157A3C}
.opt.right b{background:#157A3C;color:#FFFFFF}
.opt.wrong{background:#FDEBEA;color:#17212F}
.opt.wrong b{background:#C62828;color:#FFFFFF}
.res.g{color:#157A3C}
.res.r{color:#C62828}
.expl{color:#17212F}
#composer{background:#FFFFFF;border-top:1px solid #D5DCE6}
#inp{color:#17212F;background:#FFFFFF;border:1px solid #D5DCE6;border-radius:6px}
#inp::placeholder{color:#56657A}
#inp:focus{border-color:#1457B8}
.cbtn{border-radius:6px}
#mic{background:#FFFFFF;color:#1457B8}
#navBtn{background:#FFFFFF}
#mic.live{background:#C62828;color:#FFFFFF;animation:none}
#send{background:#1457B8;color:#FFFFFF}
#replayBar{background:#FFFFFF;border-top:1px solid #D5DCE6}
.float{color:#1457B8}
#scrim{background:rgba(23,33,47,0.55)}
#drawer{background:#FFFFFF;border-left:1px solid #D5DCE6}
.dhead{border-bottom:1px solid #D5DCE6}
.tab{background:#FFFFFF;color:#56657A;border-radius:6px}
.tab.sel{background:#1457B8;color:#FFFFFF}
.card{background:#FFFFFF;border:1px solid #D5DCE6;border-radius:6px}
.card .s{color:#56657A}
.sbtn{background:#FFFFFF;color:#17212F;border-radius:6px}
.sbtn.gold{background:#1457B8;color:#FFFFFF}
.sbtn.red{background:#FDEBEA;color:#C62828}
.empty{color:#56657A}
.acc .k{border-bottom:1px solid #D5DCE6}
.acc .k span{color:#56657A}
.lvl{background:#FFFFFF;border-radius:6px}
.bar{background:#F3F6FA}
.bar i{background:#1457B8}
#sheet{background:rgba(23,33,47,0.55)}
.sh{background:#FFFFFF;border-top:2px solid #1457B8}
.sh p{color:#17212F}
.sh input{color:#17212F;background:#FFFFFF;border:1px solid #D5DCE6;border-radius:6px}
@media (min-width:600px){body{background:#FFFFFF}}
header{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
#load,#goal{background:#FFFFFF}
#composer{background:#FFFFFF}
#inp{background:#FFFFFF}
#mic{background:#FFFFFF}
#chat{background:#F3F6FA}
#chat .bub{background:#FFFFFF;color:#17212F;box-shadow:none}
#chat .bot .bub::before{border-color:transparent #D5DCE6 transparent transparent}
#chat .me .bub{background:#F3F6FA;color:#17212F}
#chat .me .bub::after{border-color:transparent transparent transparent #D5DCE6}
#chat .meta,#chat .me .meta{color:#56657A}
#chat .tick{color:#1457B8}
#chat .daysep span{background:#FFFFFF;color:#56657A;box-shadow:none}
#chat .main{color:#17212F}
#chat .also{border-top-color:#D5DCE6}
#chat .also h5{color:#1457B8}
#chat .also p{color:#17212F}
#chat .also p::before{color:#1457B8}
#chat .crumb{color:#1457B8}
#chat .note{color:#56657A}
#chat .trend{color:#1457B8}
#chat .stats{background:#F3F6FA;border-color:#D5DCE6}
#chat .stats div+div{border-left-color:#D5DCE6}
#chat .stats b{color:#1457B8}
#chat .stats small{color:#56657A}
#chat .tag{background:#F3F6FA;color:#157A3C}
#chat .tag.bk{background:#E6EEFA;color:#1457B8}
#chat .tag.n{background:#F3F6FA;color:#17212F}
#chat .tag.o{background:#F3F6FA;color:#1457B8}
#chat .bm{color:#1457B8}
#chat .bm.on{color:#1457B8}
#chat .list p{color:#17212F}
#chat .list p b{color:#1457B8}
#chat .list p em{color:#56657A}
#chat .cur{color:#17212F}
#chat .hintBtn{background:#F3F6FA;color:#1457B8;border:1px dashed #1457B8}
#chat .how{background:#F3F6FA;border:1px solid #D5DCE6}
#chat .how h6{color:#1457B8}
#chat .etags span{background:#F3F6FA;color:#17212F}
#chat .pq{background:#FFFFFF;border-left-color:#1457B8}
#chat .pq .lbl{color:#1457B8}
#chat .pq .q{color:#17212F}
#chat .pq li{color:#17212F;background:#F3F6FA}
#chat .pq li.ok{background:#F3F6FA;color:#157A3C}
#chat .chip{background:#FFFFFF;color:#17212F;box-shadow:none}
#chat .chip.gold,#chat .chip.sel{background:#1457B8;color:#FFFFFF}
#chat .chip.ghost{background:#FFFFFF;color:#56657A}
#chat .onbq .cnt{color:#1457B8}
#chat .mcq .tagx{color:#1457B8}
#chat .mcq .q{color:#17212F}
#chat .opt{background:#F3F6FA;color:#17212F}
#chat .opt b{background:#FFFFFF;color:#1457B8}
#chat .opt.right{background:#F3F6FA;color:#157A3C}
#chat .opt.right b{background:#157A3C;color:#FFFFFF}
#chat .opt.wrong{background:#F3F6FA;color:#C62828}
#chat .opt.wrong b{background:#C62828;color:#FFFFFF}
#chat .res.g{color:#157A3C}
#chat .res.r{color:#C62828}
#chat .expl{color:#17212F}
#chat .dots i{background:#1457B8}
#drawer{border-right:1px solid #D5DCE6;box-shadow:none}
.phead{background:#FFFFFF;border-radius:6px}
.phead b{color:#1457B8}
.phead small{color:#56657A}
.prow{background:#FFFFFF;color:#17212F;border-radius:6px}
.prow i{color:#1457B8}
.prow em{color:#1457B8}
.prow:active{background:#FFFFFF}
.prow.sel{background:#1457B8;color:#FFFFFF}
.prow.sel i{color:#17212F}
.prow.red span{color:#C62828}
.lrow{background:#FFFFFF;border-radius:6px}
.lrow b{color:#56657A}
.lrow.done span{color:#157A3C}
.lrow.cur{background:#1457B8;color:#FFFFFF}
.lrow.cur b{color:#17212F}
.dbody .note{color:#56657A}
.xmore{color:#1457B8;background:#E6EEFA;border:1px solid #1457B8;border-radius:8px}
.xlist{background:#F3F6FA;border-left:3px solid #1457B8}
.xlist li{color:#17212F;border-bottom:1px dashed #1457B8}
#chat .pq.mine{border-left-color:#157A3C;background:#F3F6FA}
.olans{color:#157A3C;background:#F3F6FA}
.yr{background:#F3F6FA;border:1px solid #D5DCE6;border-radius:8px}
.yr b{color:#1457B8}
.yr small{color:#1457B8}
#ctx{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
.cx{color:#1457B8;background:#FFFFFF;border-radius:6px}
.arr{color:#1457B8;animation:none}
#langBtn{color:#FFFFFF;background:#1457B8;border-radius:6px}
.pk #navBtn{background:#1457B8}
.ncell{background:#F3F6FA;color:#17212F;box-shadow:none;border-radius:6px}
.ncell small{color:#56657A}
.ncell.sel{background:#1457B8}
.ncell.sel small{color:#1457B8}
#chat .qline{color:#17212F}
.pk #drawer{border-top:2px solid #1457B8;box-shadow:none}
.pk .grab{background:#F3F6FA}
.pquick button{color:#FFFFFF;background:#1457B8;border-radius:6px}
.prow.hot{background:#FFFFFF}
.segb{color:#17212F;background:#FFFFFF;border-radius:6px}
.segb.sel{background:#1457B8;color:#FFFFFF}
.pcell{background:#FFFFFF;color:#17212F;border-radius:6px}
.pcell i{color:#1457B8}
.pcell em{color:#1457B8}
.pcell:active{background:#FFFFFF}
*,*::before,*::after{text-shadow:none!important;clip-path:none!important}
header{background:#1457B8;border-bottom:0}.badge{background:#fff;border-radius:6px;height:34px}.badge span{color:#1457B8}
.ttl b{background:none;color:#fff;font-size:14.5px}.hstat{font-size:12.5px;gap:1px}.ttl small{color:#DBE7F8}#langBtn,#menuBtn{padding:0 6px}#menuBtn{width:30px}#hStreak,#hPts{color:#fff}
#langBtn{background:#fff;color:#1457B8;height:28px}#menuBtn{background:none;color:#fff}
#chat{background-color:#fff!important;background-image:none!important}
#chat .bub{border:1px solid #D5DCE6;border-radius:8px}.bot .bub::before,.me .bub::after{display:none}#chat .me .bub{background:#E6EEFA;border-color:#DBE7F8}
.big,#chat .big{background:none;color:#1457B8}
#chat .chip{box-shadow:inset 0 0 0 1px #1457B8;color:#1457B8;border-radius:6px;min-height:34px;padding:5px 12px}#chat .chip.gold,#chat .chip.sel{color:#fff}#chat .chip.ghost{box-shadow:inset 0 0 0 1px #B9C4D3;color:#56657A}
.ncell{box-shadow:inset 0 0 0 1px #D5DCE6;min-height:44px}#chat .ncell.sel,#chat .ncell.sel b,#chat .ncell.sel small{color:#fff}
#goal,#load{background:#F3F6FA}#goal .gb{background:#D5DCE6}#goalBar{background:#1457B8!important}
.cx{background:#fff;color:#17212F;box-shadow:inset 0 0 0 1px #B9C4D3}#ctx{background:#fff}
#composer{background:#fff;border-top:1px solid #D5DCE6}#inp{background:#fff;border:1px solid #B9C4D3;border-radius:6px;color:#17212F}#inp::placeholder{color:#66758A}
#mic,#navBtn,.pk #navBtn{background:#E6EEFA;color:#1457B8}#mic.live{background:#C62828;color:#fff}#send{color:#fff}
.phead{background:#E6EEFA}.phead b{color:#17212F}.phead small{color:#56657A}
.prow,.pcell{background:#fff;color:#17212F;box-shadow:inset 0 0 0 1px #D5DCE6;min-height:36px}.prow.sel{color:#fff}.prow.sel i,.prow.sel em{color:#fff}.prow.red span{color:#C62828}
.lrow{background:#F3F6FA}.lrow.cur,.lrow.cur b{color:#fff}.lrow.cur{background:#1457B8}.lrow.done span{color:#157A3C}
.sbtn,.segb{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}.sbtn.gold,.segb.sel{background:#1457B8;color:#fff}.sbtn.red{background:#fff;color:#C62828;box-shadow:inset 0 0 0 1px #C62828}
.pk #drawer,.sh{border-top:1px solid #D5DCE6}.grab{background:#B9C4D3!important}.hintBtn,#chat .hintBtn{border:1px solid #1457B8}
.pq li.ok,#chat .pq li.ok{color:#157A3C}
''';

const kPlainWebMap = r'''
body.light{--bg0:#FFFFFF;--bg1:#F3F6FA;--bg2:#F3F6FA;--ink:#17212F;--ink2:#1457B8;--muted:#56657A;--gold:#1457B8;--gold2:#1457B8;--gold3:#1457B8;--card:#F3F6FA;--card2:#F3F6FA;--line:#D5DCE6;--shadow:#F3F6FA;--hl:#157A3C;--sheet:#FFFFFF;--sheet2:#F3F6FA;--ok:#157A3C;--bad:#C62828;color-scheme:light}
html,body.light{background:#FFFFFF;color:#17212F}
body.light .bgfx{background:#FFFFFF}
body.light .bgfx .orb{filter:none}
body.light .bgfx .o1{background:#1457B8}
body.light .bgfx .o2{background:#1457B8}
body.light .topbar{background:#FFFFFF;backdrop-filter:none;-webkit-backdrop-filter:none;border-bottom:1px solid #D5DCE6}
body.light .topbar{background:#FFFFFF}
body.light .brand b{color:#1457B8}
body.light .brand b{color:#17212F}
body.light .brand span{color:#56657A}
body.light .ibtn{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .ibtn svg{stroke:#17212F}
body.light .footer{color:#56657A;background:#FFFFFF;border-top:1px solid #D5DCE6}
body.light .footer{background:#FFFFFF}
body.light .footer b{color:#1457B8}
body.light .footer b{color:#17212F}
body.light .hero{border-radius:8px;background:#FFFFFF;border:1px solid #D5DCE6;box-shadow:none}
body.light .hero{background:#1457B8}
body.light .hero:after{background:#E6EEFA}
body.light .chip{border-radius:8px;background:#E6EEFA;color:#1457B8;border:1px solid #D5DCE6}
body.light .hero h1{color:#17212F}
body.light .hero h1 small{color:#1457B8}
body.light .hero p{color:#17212F}
body.light .stat{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .stat b{color:#1457B8}
body.light .stat span{color:#17212F}
body.light .cta{border-radius:8px;color:#FFFFFF;background:#1457B8;box-shadow:none}
body.light .hsec:after{background:#F3F6FA}
body.light .tcard{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .tcard:before{background:#1457B8}
body.light .tcard .ti{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8}
body.light .tcard .tn{color:#56657A}
body.light .tcard .tp{color:#56657A}
body.light .tip{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .join{border-radius:8px;background:#E6EEFA;border:1px solid #1457B8}
body.light .join h3{color:#1457B8}
body.light .join h3{color:#17212F}
body.light .join p{color:#1457B8}
body.light .join .fee div{border-radius:8px;background:#F3F6FA;color:#1457B8}
body.light .join .fee b{color:#17212F}
body.light .jbtns button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .jbtns button.g{background:#1457B8;color:#FFFFFF}
body.light .root{background:#FFFFFF;box-shadow:none}
body.light .root b{color:#17212F}
body.light .root span{color:#1457B8}
body.light .root:after{border:1.5px dashed #D5DCE6;animation:none}
body.light .topic{border-radius:8px;background:#F3F6FA;border:1.5px solid #1457B8;box-shadow:none}
body.light .topic{background:#F3F6FA;box-shadow:none}
body.light .topic .ic{border-radius:8px;background:#E6EEFA}
body.light .topic .tx small{color:#1457B8}
body.light .topic .tx small{color:#17212F}
body.light .topic .tx em{color:#56657A}
body.light .tog{background:#1457B8;color:#FFFFFF;box-shadow:none}
body.light .res{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8;backdrop-filter:none;-webkit-backdrop-filter:none}
body.light .rb{border-radius:8px}
body.light .sec{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .sec:before{background:#1457B8}
body.light .sec .sn{color:#1457B8}
body.light .sec .sn{color:#17212F}
body.light .sec .bk{border-radius:8px;background:#F3F6FA}
body.light .sec .cnt{border-radius:8px;border:1.5px solid #1457B8;color:#17212F}
body.light .sec.open .cnt{background:#1457B8;color:#FFFFFF}
body.light .sec{background:#FFFFFF;box-shadow:none}
body.light .res{background:#FFFFFF}
body.light .sec.read .sn:after{color:#157A3C}
body.light .leaf{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8;color:#17212F}
body.light .leaf{background:#F3F6FA}
body.light .leaf .lt{color:#1457B8}
body.light .leaf.open{background:#1457B8;color:#FFFFFF}
body.light .leaf.open .lt{color:#17212F}
body.light .exp{border-radius:8px;background:#FFFFFF;border:1.5px solid #1457B8;box-shadow:none}
body.light .exp{background:#FFFFFF;color:#1457B8}
body.light .exp b{color:#157A3C}
body.light .exp .bt{color:#1457B8}
body.light .exp th{background:#F3F6FA}
body.light .exp td{border-top:1px solid #D5DCE6}
body.light .exp .go{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8}
body.light .node:active>.topic,body.light .node:active>.sec,body.light .node:active>.leaf{filter:none}
body.light .toolbar{border-radius:8px;background:#FFFFFF;border:1px solid #D5DCE6;backdrop-filter:none;-webkit-backdrop-filter:none;box-shadow:none}
body.light .toolbar{background:#FFFFFF}
body.light .toolbar button{border-radius:8px}
body.light .toolbar button:active{background:#F3F6FA}
body.light .toolbar svg{stroke:#17212F}
body.light .toolbar .sep{background:#F3F6FA}
body.light .hint{border-radius:8px;background:#1457B8;color:#FFFFFF;box-shadow:none}
body.light .toast{border-radius:8px;background:#FFFFFF;color:#17212F;border:1px solid #1457B8}
body.light #search{background:#FFFFFF;backdrop-filter:none}
body.light #search .bar{border-bottom:1px solid #D5DCE6}
body.light #search input{border-radius:8px;border:1px solid #D5DCE6;background:#F3F6FA;color:#17212F}
body.light #search input:focus{border-color:#1457B8}
body.light .sr{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .sr .d{background:#1457B8;box-shadow:none}
body.light .sr span{color:#56657A}
body.light .sempty{color:#56657A}
body.light #shade{background:rgba(23,33,47,0.5)}
body.light #sheet{background:#FFFFFF;box-shadow:none}
body.light .sh-head{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
body.light .sh-grip{background:#F3F6FA}
body.light .sh-ic{border-radius:8px;background:#E6EEFA}
body.light .sh-t small{color:#1457B8}
body.light .sh-t small{color:#17212F}
body.light .sh-t span{color:#56657A}
body.light .toc button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .n-intro{color:#1457B8;border-radius:8px;background:#F3F6FA;border-left:4px solid #1457B8}
body.light .n-h{color:#C62828}
body.light .n-h{color:#C62828}
body.light .n-h small{color:#1457B8}
body.light .n-hen{color:#56657A}
body.light .n-p{color:#1457B8}
body.light .n-ul li{border-bottom:1px dashed #D5DCE6}
body.light .n-ul li:before{background:#1457B8}
body.light .n-ul li{color:#1457B8}
body.light .n-ul b,body.light .n-tbl b,body.light .n-box b{color:#157A3C}
body.light .ex{color:#56657A;border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .n-tbl{border-radius:8px;border:1px solid #D5DCE6}
body.light .n-tbl th{background:#F3F6FA}
body.light .n-tbl td{border-top:1px solid #D5DCE6}
body.light .n-tbl tr:nth-child(even) td{background:#F3F6FA}
body.light .n-tbl td:first-child{background:#F3F6FA}
body.light .n-box{border-radius:8px;border:1.5px solid #1457B8;background:#F3F6FA}
body.light .n-box h4{color:#1457B8}
body.light .n-fig{border-radius:8px;border:1px solid #D5DCE6;background:#FFFFFF}
body.light .n-fig figcaption{color:#1457B8}
body.light .n-end{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .n-brand{color:#56657A}
body.light #imgv{background:rgba(23,33,47,0.94)}
body.light #imgv .x{background:#F3F6FA}
body.light #quiz{background:#FFFFFF}
body.light .qz-head{border-bottom:1px solid #D5DCE6;background:#FFFFFF}
body.light .qz-head .brand b{color:#17212F}
body.light .qprog{background:#F3F6FA}
body.light .qprog i{background:#1457B8}
body.light .qmeta{color:#56657A}
body.light .qscore{color:#157A3C}
body.light .opt{border-radius:8px;background:#F3F6FA;border:1.5px solid #D5DCE6}
body.light .opt .l{border-radius:8px;background:#F3F6FA}
body.light .opt.ok{border-color:#157A3C;background:#F3F6FA}
body.light .opt.ok .l{background:#157A3C;color:#FFFFFF}
body.light .opt.bad{border-color:#C62828;background:#F3F6FA}
body.light .opt.bad .l{background:#C62828;color:#FFFFFF}
body.light .xp{border-radius:8px;background:#F3F6FA;border-left:4px solid #1457B8}
body.light .xp h5{color:#1457B8}
body.light .xp h5{color:#1457B8}
body.light .xp .src{color:#56657A}
body.light .qstart p{color:#56657A}
body.light .qcount button{border-radius:8px;background:#F3F6FA;border:1.5px solid #D5DCE6}
body.light .qcount button.on{border-color:#1457B8;background:#F3F6FA}
body.light .ring span{color:#56657A}
body.light .btn2{border-radius:8px;background:#F3F6FA;border:1.5px solid #D5DCE6}
body.light .rv{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .rv .a{color:#157A3C}
body.light .rv .y{color:#C62828}
body.light .ibtn.lng b{border:1.5px solid #1457B8;color:#1457B8}
body.light .ibtn.lng b{color:#1457B8}
body.light .intro{border-radius:8px;background:#FFFFFF;border:1px solid #D5DCE6;box-shadow:none}
body.light .intro:before{background:#E6F4EB;filter:none}
body.light .chip.gold{background:#1457B8;color:#FFFFFF}
body.light .intro h1{color:#17212F}
body.light .intro h1 em{color:#1457B8}
body.light .intro p{color:#17212F}
body.light .intro p b{color:#17212F}
body.light .exams span{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;color:#17212F}
body.light .feats div{color:#17212F;border-radius:8px;background:#F3F6FA}
body.light .en-note{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;color:#17212F}
body.light .hprog div{color:#17212F}
body.light .hprog div b{color:#1457B8}
body.light .hprog i{background:#F3F6FA}
body.light .hprog u{background:#1457B8}
body.light .tcard .lock,body.light .tcard .free{border-radius:8px}
body.light .tcard .free{background:#F3F6FA;color:#157A3C;border:1px solid #157A3C}
body.light .prem-bn{border-radius:8px;background:#1457B8;border:1px solid #1457B8;color:#FFFFFF;box-shadow:none}
body.light .prem-bn div{color:#1457B8}
body.light .prem-bn b{color:#1457B8}
body.light .prem-bn i{color:#1457B8}
body.light .prem-ok{border-radius:8px;color:#1457B8;background:#F3F6FA;border:1px solid #1457B8}
body.light .mine button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .mine b{color:#1457B8}
body.light .mine b{color:#1457B8}
body.light .mine span{color:#1457B8}
body.light .howto{border-radius:8px;background:#F3F6FA;border:1.5px dashed #1457B8}
body.light .cta3 button{border-radius:8px;color:#17212F}
body.light .wa{background:#157A3C!important;color:#FFFFFF!important}
body.light .cl{background:#1457B8!important;color:#FFFFFF!important}
body.light .tg{background:#1457B8!important;color:#FFFFFF!important}
body.light .links button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .topic.locked{filter:none}
body.light .topic .tx small u{color:#157A3C}
body.light .leaf .lm{color:#157A3C}
body.light .leaf.done{box-shadow:none}
body.light .leaf.rev{box-shadow:none}
body.light .leaf.open .lm{color:#17212F}
body.light .sec.read .cnt{background:#F3F6FA;color:#157A3C}
body.light .exp .ehint{color:#56657A;border-radius:8px;background:#F3F6FA;border:1px dashed #D5DCE6}
body.light #actShade{background:#F3F6FA}
body.light #acts{border-radius:8px;background:#FFFFFF;border:1.5px solid #1457B8;box-shadow:none}
body.light .ac-ar{background:#FFFFFF}
body.light .ac-ar.down{border-right:1.5px solid #1457B8;border-bottom:1.5px solid #1457B8}
body.light .ac-ar.up{border-left:1.5px solid #1457B8;border-top:1.5px solid #1457B8}
body.light .ac-head span{color:#56657A}
body.light .ac-head .ok{color:#157A3C}
body.light .ac-head .rv{color:#1457B8}
body.light .ac-grid button{border-radius:8px;background:#F3F6FA;border:1.3px solid #D5DCE6}
body.light .ac-grid .a1.on{border-color:#157A3C;background:#F3F6FA}
body.light .ac-grid .a2.on{border-color:#1457B8;background:#F3F6FA}
body.light .ac-grid .a3.on{border-color:#1457B8;background:#F3F6FA}
body.light .ac-grid .a4{border-color:#C62828}
body.light .ac-res{border-top:1px dashed #D5DCE6}
body.light .ac-res button{border-radius:8px;color:#1457B8}
body.light .ac-res button:active{background:#F3F6FA}
body.light .ac-note{color:#56657A}
body.light .n-tip{border-radius:8px;color:#1457B8;background:#F3F6FA;border:1px dashed #D5DCE6}
body.light .n-ul li.l-r:before{background:#157A3C}
body.light .n-ul li.l-r{background:#F3F6FA}
body.light .n-ul li.l-v{background:#F3F6FA}
body.light .n-ul li.l-v:before{background:#1457B8}
body.light .n-tbl.l-r,body.light .n-box.l-r{outline:2px solid #1457B8}
body.light .n-tbl.l-v,body.light .n-box.l-v{outline:2px solid #1457B8}
body.light .cta.pink{background:#1457B8;color:#FFFFFF}
body.light .ovl{background:#FFFFFF}
body.light .fc-pick button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;border-left:4px solid #1457B8}
body.light .fc-pick span{color:#56657A}
body.light .cf{border-radius:8px;border:1.5px solid #1457B8;box-shadow:none}
body.light .cf.front{background:#FFFFFF}
body.light .cf.front small{color:#56657A}
body.light .cf.front b{color:#17212F}
body.light .cf.front span{color:#1457B8}
body.light .cf.front span{color:#1457B8}
body.light .cf.back{background:#FFFFFF}
body.light .cf.back small{color:#1457B8}
body.light .cf.back small{color:#17212F}
body.light .cf.back .fbody b{color:#157A3C}
body.light .cf.back .fbody th{background:#F3F6FA}
body.light .cf.back .fbody td{border-top:1px solid #D5DCE6}
body.light .fc-btns button{border-radius:8px}
body.light .fc-btns .fa{background:#F3F6FA;border:1.5px solid #1457B8}
body.light .fc-btns .fk{background:#F3F6FA;border:1.5px solid #157A3C}
body.light .ab-hero b{color:#1457B8}
body.light .ab-hero b{color:#17212F}
body.light .ab-hero span{color:#56657A}
body.light .ab-card{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .ab-card p{color:#1457B8}
body.light .ab-list{border-radius:8px;border:1px solid #D5DCE6}
body.light .ab-r{background:#F3F6FA;border-bottom:1px solid #D5DCE6}
body.light .ab-r span{color:#56657A}
body.light .ab-r em{color:#56657A}
body.light .un-p{color:#1457B8}
body.light .un-list{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .un-id{color:#56657A}
body.light .un-id b{color:#17212F;background:#F3F6FA}
body.light .un-code{border-radius:8px;border:1.5px dashed #D5DCE6}
body.light .un-code input{border-radius:8px;border:1px solid #D5DCE6;background:#F3F6FA;color:#17212F}
body.light .un-code input:focus{border-color:#1457B8}
body.light .un-code button{border-radius:8px;background:#1457B8;color:#FFFFFF}
body.light .un-code small.bad{color:#C62828}
body.light .un-note{color:#56657A}
body.light #drShade{background:rgba(23,33,47,0.5)}
body.light #drawer{background:#FFFFFF;box-shadow:none}
body.light .dr-top{background:#FFFFFF;border-bottom:1px solid #D5DCE6}
body.light .dr-top b{color:#1457B8}
body.light .dr-top span{color:#17212F}
body.light .dr-h{color:#56657A}
body.light .dr-i:active{background:#F3F6FA}
body.light .dr-i i{border-radius:8px;background:#F3F6FA}
body.light .dr-i span{color:#56657A}
body.light .dr-i em{color:#157A3C}
body.light .dr-i u{border-radius:8px;background:#F3F6FA;color:#56657A}
body.light .dr-i.on{background:#F3F6FA}
body.light .dr-i.on i{background:#F3F6FA}
body.light .dr-cta button{border-radius:8px}
body.light #welcome{background:#FFFFFF;backdrop-filter:none}
body.light .wl-card{border-radius:8px;background:#FFFFFF;border:1px solid #1457B8;box-shadow:none;color:#17212F}
body.light .wl-top b{color:#1457B8}
body.light .wl-top span{color:#17212F}
body.light .wl-lead{color:#17212F}
body.light .wl-lead b{color:#17212F}
body.light .wl-steps div{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .wl-steps i{background:#1457B8;color:#FFFFFF}
body.light .wl-steps p{color:#17212F}
body.light .wl-steps p b{color:#17212F}
body.light .wl-feat span{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .wl-no{color:#17212F}
body.light .wl-tap{color:#1457B8}
body.light .cf.front em{color:#56657A}
body.light .co-bub{border-radius:8px;color:#17212F;background:#FFFFFF;border:1.5px solid #1457B8;box-shadow:none}
body.light .exp .ebar .go{border-radius:8px;color:#FFFFFF;background:#1457B8;box-shadow:none}
body.light .exp .ei{border-radius:8px;background:#F3F6FA;border:1.3px solid #D5DCE6}
body.light .exp .ei small{color:#56657A}
body.light .exp .e1.on{border-color:#157A3C;background:#F3F6FA}
body.light .exp .e2.on{border-color:#1457B8;background:#F3F6FA}
body.light .exp .e3.on{border-color:#1457B8;background:#F3F6FA}
body.light .exp .e1 i{color:#17212F}
body.light .lst-h{color:#56657A}
body.light .mk{border-radius:8px;background:#F3F6FA;border:1.5px solid #1457B8}
body.light .mk-h em{color:#56657A}
body.light .mk-h .ok{color:#157A3C}
body.light .mk-h .rv{color:#1457B8}
body.light .mk-g button{border-radius:8px;background:#F3F6FA;border:1.3px solid #D5DCE6;color:#17212F}
body.light .mk-g .m1.on{border-color:#157A3C;background:#F3F6FA}
body.light .mk-g .m2.on{border-color:#1457B8;background:#F3F6FA}
body.light .mk-g .m3.on{border-color:#1457B8;background:#F3F6FA}
body.light .mk-g .m4{border-color:#C62828}
body.light .mk-r button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;color:#17212F}
body.light .n-sec .mk-g button,body.light .mk-r button{color:#17212F}
body.light .exbar{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8;color:#17212F}
body.light .intro.sp{background:#FFFFFF}
body.light .chip.sp{background:#FDEBEA;border-color:#C62828;color:#C62828}
body.light .wl-ex{color:#1457B8}
body.light .wl-ex{color:#1457B8}
body.light .trk-card{border-radius:8px;background:#FFFFFF;border:1px solid #D5DCE6;box-shadow:none}
body.light .n-p.big{color:#17212F;border-radius:8px;background:#F3F6FA}
body.light .n-h3{color:#1457B8}
body.light .n-h3{color:#17212F}
body.light .n-box.exm{background:#F3F6FA}
body.light .n-p.l-r{outline:2px solid #1457B8}
body.light .n-p.l-v{outline:2px solid #1457B8}
body.light .n-box li.l-r{color:#17212F}
body.light .n-box li.l-r::marker{color:#157A3C}
body.light .card3d.ol .ola{color:#157A3C}
body.light .olt{border-radius:8px;background:#F3F6FA;color:#1457B8}
body.light .olt{color:#1457B8}
body.light .qtag{border-radius:8px;background:#F3F6FA;border:1px solid #1457B8}
body.light .qst{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .wl-foot{border-top:1px solid #D5DCE6;background:#FFFFFF}
body.light .wl-steps div{border-radius:8px}
body.light .pick{border-radius:8px;background:#FFFFFF;border:2px solid #1457B8;box-shadow:none;color:#17212F}
body.light .pk-h{color:#1457B8;border-bottom:1px solid #D5DCE6}
body.light .pk-h small{color:#17212F}
body.light .pk-s b{color:#17212F}
body.light .pk-n{background:#1457B8;color:#FFFFFF}
body.light .pk-sel select{color:#17212F;border-radius:8px;background:#F3F6FA;border:1px solid #1457B8}
body.light .pick{border-radius:8px}
body.light .pick .exbar{border-radius:8px}
body.light .pick .cta{border-radius:8px}
body.light .un-hd{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6}
body.light .un-hd small{color:#56657A}
body.light .un-st i{background:#1457B8;color:#FFFFFF}
body.light .un-pl{border-radius:8px;background:#F3F6FA;border:1.5px solid #D5DCE6;color:#17212F}
body.light .un-pl span{color:#56657A}
body.light .un-pl em{border-radius:8px;background:#157A3C;color:#FFFFFF}
body.light .un-pl.on{border-color:#1457B8;background:#F3F6FA;box-shadow:none}
body.light .un-pl.on span{color:#17212F}
body.light .un-upi,body.light .un-id2{color:#56657A}
body.light .un-upi b,body.light .un-id2 b{color:#17212F}
body.light .un-id2{border-radius:8px;background:#F3F6FA}
body.light .un-upi button,body.light .un-id2 button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;color:#17212F}
body.light .resume{border-radius:8px;background:#F3F6FA;border:1.3px solid #1457B8}
body.light .resume small{color:#56657A}
body.light .resume u{color:#1457B8}
body.light .sbj button{border-radius:8px;background:#F3F6FA;border:1.3px solid #D5DCE6}
body.light .chs button{border-radius:8px;background:#F3F6FA;border:1.3px solid #D5DCE6}
body.light .chs small{color:#56657A}
body.light .pick .chs small.fr{color:#157A3C!important}
body.light .sbj .on,body.light .chs .on{border-color:#1457B8;background:#F3F6FA}
body.light .tps button{border-radius:8px;background:#F3F6FA;border:1px solid #D5DCE6;border-left:4px solid #1457B8}
body.light .tps span{color:#56657A}
body.light .tps em{color:#157A3C}
body.light .tps u{color:#157A3C}
body.light .leaf{border-radius:8px}
body.light .rc{border-radius:8px;background:#F3F6FA;border-left:3px solid #1457B8}
body.light .rc small{color:#56657A}
body.light .more{color:#56657A}
body.light .lseg{border-radius:8px;border:1.3px solid #1457B8;background:#F3F6FA}
body.light .lseg button{color:#17212F}
body.light .lseg .on{background:#1457B8;color:#FFFFFF}
body.light .dr-l i{border-radius:8px;background:#F3F6FA}
body.light .sbj button:not(.on),body.light .chs button:not(.on),body.light .tps button{background:#F3F6FA;border-color:#D5DCE6}
body.light .tps button{border-left-color:#1457B8}
body.light .pick .chs small,body.light .pick .tps span{color:#1457B8}
body.light .stage:after{background:#FFFFFF;border-top:1px solid #D5DCE6}
body.light *,body.light *::before,body.light *::after{text-shadow:none!important;clip-path:none!important}
body.light .bgfx{display:none!important}
body.light [style*="--c:"],body.light [style*="--c :"]{--c:#1457B8!important}body.light [style*="--rc"]{--rc:#1457B8!important}body.light .rb{background:#fff!important;border:1px solid #1457B8!important;color:#1457B8!important}
body.light #links path{stroke:#7FA3DA!important}body.light #links path:not([fill=none]){fill:#7FA3DA!important}body.light svg .pr{stroke:#1457B8!important}
body.light .lseg button{border-radius:5px}
''';
