// Graba los efectos que el juego web sintetiza (audio.js, magia.js, trampas.js) y saca la tabla SMAP definitiva.
// Se ejecuta después de exportar.js.
// Uso: npm i node-web-audio-api && node herramientas/sintesis.js [site] [datos]
const fs = require("fs"), vm = require("vm"), path = require("path");
const { OfflineAudioContext } = require(require.resolve("node-web-audio-api", { paths: [process.cwd(), __dirname] }));
const SITE = process.argv[2] || path.join(require("os").homedir(), "Desktop", "Viledepths", "site");
const OUT = process.argv[3] || path.join(__dirname, "..", "datos");
const rd = (f) => fs.readFileSync(path.join(SITE, f), "utf8");
const HZ = 22050;
const ctx = vm.createContext({
  window: {}, G: {}, P: {}, console, setTimeout: () => 0, setInterval: () => 0,
  document: { createElement: () => ({}), body: { append() {} } },
  lerp: (a, b, t) => a + (b - a) * t, clamp: (v, a, b) => Math.max(a, Math.min(b, v)),
});
const run = (c) => vm.runInContext(c, ctx);
run(rd("audio.js"));
const bloque = (src, nombre) => {
  const a = src.indexOf("Object.assign(" + nombre + ", {");
  return src.slice(a, src.indexOf("\n});", a) + 4);
};
for (const f of ["magia.js", "trampas.js"]) { const s = rd(f); run(bloque(s, "SMAP") + "\n" + bloque(s, "SFX")); }
run(rd("sonido.js"));
fs.writeFileSync(path.join(OUT, "smap.json"), JSON.stringify(run("SMAP")));
(async () => {
  const sal = {};
  for (const n of run("Object.keys(SFX)")) {
    const C = new OfflineAudioContext(1, HZ * 4, HZ);
    const nada = C.createGain();
    const ruido = C.createBuffer(1, HZ * 2, HZ);
    const d = ruido.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    Object.assign(run("AU"), { ctx: C, t: 0.001, root: 38, fx: C.destination, mus: C.destination, fr: nada, mr: nada, noise: ruido });
    run("SFX")[n]();
    const x = (await C.startRendering()).getChannelData(0);
    let fin = x.length;
    while (fin > 0 && Math.abs(x[fin - 1]) < 0.002) fin--;
    if (fin < 100) continue;
    const b = Buffer.alloc(fin * 2);
    for (let i = 0; i < fin; i++) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x[i])) * 32000), i * 2);
    sal[n] = b.toString("base64");
  }
  fs.writeFileSync(path.join(OUT, "sintesis.json"), JSON.stringify(sal));
  console.log(Object.entries(sal).map(([k, v]) => k + " " + (v.length * 0.375 / HZ).toFixed(2) + "s").join(", "));
  process.exit(0);
})();
