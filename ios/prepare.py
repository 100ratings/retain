from pathlib import Path
import shutil, json, struct, zlib, math
root=Path(__file__).resolve().parent
repo=root.parent
web=root/'Generated'/'Web'
web.mkdir(parents=True, exist_ok=True)
html=(repo/'index.html').read_text()
def replace(old,new):
    global html
    assert old in html, f'Incompatible web source: {old[:90]}'
    html=html.replace(old,new)
replace('localStorage.', 'window.retainNativeStorage.')
replace("const VERSION='1.5.0'", "const VERSION='1.5.5'")
replace('seedRepertoire();rotationInit();render();check(true);if(\'serviceWorker\'in navigator)navigator.serviceWorker.register(\'./sw.js\').catch(()=>{});', (root/'bridge.js').read_text()+'\nseedRepertoire();rotationInit();render();retainSend("ready","");')
replace("case'export':{let u=URL.createObjectURL", "case'export':{retainSend('export',JSON.stringify(s,null,2));return}case'webexport':{let u=URL.createObjectURL")
replace('href="./editor/"','href="https://100ratings.github.io/retain/editor/"')
replace("<strong>Atualizações</strong><p>v'+VERSION+' · <span id=\"status\">'+esc(status)+'</span></p><div class=\"actions\"><button data-act=\"check\">Verificar</button><button id=\"update\" data-act=\"update\" '+(remote&&cmp(remote,VERSION)>0?'':'disabled')+'>Atualizar aplicativo</button></div>", "<strong>Versão iOS</strong><p>v'+VERSION+' · Atualizações por nova IPA</p><p id=\"retainWidgetStatus\">Widget independente: edite sua lista na tela inicial</p>")
# The widget clipboard controls are added only to the bundled native copy.
replace("""+'</div>':'<p>Escolha as mágicas que deseja voltar a apresentar</p>')+'</div><h2>Treinar</h2>""", """+'</div>':'<p>Escolha as mágicas que deseja voltar a apresentar</p>')+'<div class="actions"><button data-act="copyrotation" '+(!list.length?'disabled':'')+'>Copiar lista para widget</button></div></div><h2>Treinar</h2>""")
replace("""">Excluir</button></div></div>').join('')+(!s.shows.length?""","""">Excluir</button></div><div class="actions"><button data-act="copyshow" data-id="'+esc(a.id)+'">Copiar lista para widget</button></div></div>').join('')+(!s.shows.length?""")
replace("case'open':s.active=k;peek();return;", "case'copyrotation':retainCopyList('rotation');return;case'copyshow':retainCopyList('show:'+k);return;case'open':s.active=k;peek();return;")
(web/'index.html').write_text(html)
for name in ['icon.svg','manifest.webmanifest']:
    shutil.copyfile(repo/name,web/name)
# Render the existing R icon without an external dependency, using its SVG path.
assets=root/'Generated'/'Assets.xcassets'
icon=assets/'AppIcon.appiconset'
icon.mkdir(parents=True,exist_ok=True)
(assets/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}}))
(icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}}))
# Existing logo path, sampled cubic segments and filled via winding/even-odd
outer=[(160,370),(160,140),(260,140)]
def cubic(points,c1,c2,end):
    p=points[-1]
    for i in range(1,33):
        t=i/32; u=1-t
        points.append(tuple(u**3*p[j]+3*u*u*t*c1[j]+3*u*t*t*c2[j]+t**3*end[j] for j in range(2)))
cubic(outer,(325,140),(360,175),(360,225))
cubic(outer,(360,265),(337,291),(302,303))
outer += [(368,370),(296,370),(226,290),(216,290),(216,370)]
inner=[(216,240),(259,240)]
cubic(inner,(287,240),(302,228),(302,205))
cubic(inner,(302,185),(287,170),(259,170))
inner += [(216,170)]
def chunk(kind,payload):
    return struct.pack('>I',len(payload))+kind+payload+struct.pack('>I',zlib.crc32(kind+payload)&0xffffffff)
raw=bytearray()
for y in range(1024):
    yy=(y+.5)/2
    crossings=[]
    for poly in [outer,inner]:
        for a,b in zip(poly,poly[1:]+poly[:1]):
            if (a[1]>yy)!=(b[1]>yy): crossings.append(a[0]+(yy-a[1])*(b[0]-a[0])/(b[1]-a[1]))
    crossings.sort()
    line=bytearray(bytes((17,19,24))*1024)
    for a,b in zip(crossings[::2],crossings[1::2]):
        lo=max(0,math.ceil(a*2-.5)); hi=min(1024,math.ceil(b*2-.5))
        line[lo*3:hi*3]=bytes((169,201,255))*(hi-lo)
    raw.extend(b'\0'+line)
(icon/'AppIcon.png').write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1024,1024,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b''))
