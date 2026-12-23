# Saca los iconos (ICONS) y sus usos (SALT, ALTI) del juego web a datos/iconos.json
# Uso: python3 herramientas/exportar_iconos.py <carpeta site> <three.min.js> <proyecto>
import asyncio, functools, http.server, json, sys, threading, shutil
from playwright.async_api import async_playwright
SITE, THREE, OUT = sys.argv[1:4]
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def translate_path(self, p):
        if p.split('?')[0].endswith('/three.min.js'):
            return THREE
        return super().translate_path(p)
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8766), functools.partial(H, directory=SITE))
threading.Thread(target=srv.serve_forever, daemon=True).start()
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path=shutil.which('google-chrome'), args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'])
        pg = await b.new_page()
        await pg.goto('http://127.0.0.1:8766/index.html')
        await pg.wait_for_function("typeof SALT!=='undefined' && typeof ICONS!=='undefined' && typeof ALTI!=='undefined'", timeout=60000)
        await pg.wait_for_timeout(3000)
        d = await pg.evaluate("JSON.stringify({iconos:ICONS, salt:Object.fromEntries(Object.entries(SALT).map(([k,v])=>[k,{n:v.n,i:v.i,c:v.c,cd:v.cd,mp:v.mp}])), alt:ALTI, dones:Object.fromEntries(Object.entries(BOONS).map(([k,b])=>[k,Array.from({length:b.mx},(_,i)=>b.v?b.v(i+1):'')])), notas:NOTAS, ayuda:[...document.querySelectorAll('#helpbox dt')].map(t=>[t.textContent,t.nextElementSibling.textContent])})")
        open(OUT + '/datos/iconos.json', 'w').write(d)
        x = json.loads(d)
        print(len(x['iconos']), list(x['salt']), x['alt'])
        await b.close()
asyncio.run(main())
