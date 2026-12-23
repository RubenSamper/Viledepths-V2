# Exporta del juego original (abierto en Chrome sin ventana) las texturas, biomas y mallas fijas de las salas.
# Uso: python3 herramientas/exportar_salas.py <site> <three.min.js> <proyecto>
import asyncio, base64, functools, http.server, json, sys, threading
from playwright.async_api import async_playwright
SITE, THREE, OUT = sys.argv[1:4]

class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def translate_path(self, p):
        return THREE if p.split('?')[0].endswith('/three.min.js') else super().translate_path(p)

JS = r"""() => {
  const png = t => t.image.toDataURL(), r = {tex:{}, mallas:{}};
  for (let b = 0; b < BIOMES.length; b++) {
    const M = biomeMats(b);
    for (const k in M) {
      r.tex[b+'_'+k] = png(M[k].map); r.tex[b+'_'+k+'_n'] = png(M[k].normalMap);
      if (M[k].emissiveMap) r.tex[b+'_'+k+'_e'] = png(M[k].emissiveMap);
    }
  }
  r.tex.grunge = png(grunge.map);
  const b64 = a => { const u = new Uint8Array(new Float32Array(a).buffer); let s=''; for (let i=0;i<u.length;i++) s+=String.fromCharCode(u[i]); return btoa(s); };
  const malla = g => { if (g.index) g = g.toNonIndexed(); const n = g.attributes.position.count;
    return { p: b64(g.attributes.position.array), u: b64(g.attributes.uv.array), c: b64(g.attributes.color ? g.attributes.color.array : new Array(n*3).fill(1)) }; };
  r.mallas.cofre = malla(chestBase); r.mallas.tapa = malla(chestLid);
  const sh = new THREE.Shape([[-1.5,0],[-1.14,0],[-1.14,1.7],[-1.05,2.15],[-.82,2.6],[-.45,3],[0,3.32],[.45,3],[.82,2.6],[1.05,2.15],[1.14,1.7],[1.14,0],[1.5,0],[1.5,3.75],[0,4.3],[-1.5,3.75]].map(p=>new THREE.Vector2(...p)));
  r.mallas.arco = malla(new THREE.ExtrudeGeometry(sh,{depth:.55,bevelEnabled:false}));
  const g = new Geo();
  for (let i=-4;i<=4;i++){ g.cyl(.035,.035,3.5,5,IRON,i*.25,1.75,0); g.cone(.05,.16,5,STEEL,i*.25,.02,0,Math.PI,0,0); }
  for (let i=0;i<5;i++) g.box(2.2,.06,.05,RUST,0,.5+i*.68,0);
  r.mallas.reja = malla(g.build());
  const t = new Geo(), R = rng(31);
  for (let i=0;i<26;i++){ const x=R.r(-1.15,1.15), h=R.r(.6,2.9);
    t.cyl(.03,.055,R.r(1,1.9),5,0x2a1d14,x,h,R.r(-.15,.15),R.r(-.4,.4),0,R.r(-1.3,1.3));
    for (let k=0;k<3;k++) t.cone(.03,.24,4,0x5a3a28,x+R.r(-.3,.3),h+R.r(-.4,.4),R.r(-.1,.1),R.r(-2,2),0,R.r(-2,2)); }
  r.mallas.espinas = malla(t.build());
  r.biomas = BIOMES;
  r.mx = {};
  const s64 = u => { let s=''; for (let i=0;i<u.length;i++) s+=String.fromCharCode(u[i]); return btoa(s); };
  for (const k in MX) { const m = MX[k]; if (!m.d) { r.mx[k] = {s:m.s,p:m.p,c:m.c}; continue; }
    const s = m.d.p.reduce((a,v)=>Math.max(a,Math.abs(v)),0) || 1, q = new Int16Array(m.d.p.length);
    m.d.p.forEach((v,i)=>q[i]=Math.round(v/s*32767));
    const c = new Uint8Array(m.d.c.length); m.d.c.forEach((v,i)=>c[i]=Math.round((v<=.0031308?v*12.92:1.055*v**(1/2.4)-.055)*255));
    r.mx[k] = {s, p:s64(new Uint8Array(q.buffer)), c:s64(c)}; }
  return r;
}"""

async def main():
    srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8766), functools.partial(H, directory=SITE))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    async with async_playwright() as p:
        b = await p.chromium.launch(channel='chrome', args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        pg = await b.new_page()
        await pg.goto('http://127.0.0.1:8766/index.html')
        await pg.wait_for_timeout(8000)
        r = await pg.evaluate(JS)
        await b.close()
    for k, v in r['tex'].items():
        open(f'{OUT}/datos/texturas/{k}.png', 'wb').write(base64.b64decode(v.split(',')[1]))
    json.dump({'biomas': r['biomas'], 'mallas': r['mallas']}, open(f'{OUT}/datos/salas.json', 'w'))
    mx = json.load(open(f'{OUT}/datos/modelos.json'))
    nuevos = sorted(set(r['mx']) - set(mx))
    mx.update({k: r['mx'][k] for k in nuevos})
    json.dump(mx, open(f'{OUT}/datos/modelos.json', 'w'))
    print('texturas', len(r['tex']), 'biomas', len(r['biomas']), 'modelos nuevos', nuevos)

asyncio.run(main())
