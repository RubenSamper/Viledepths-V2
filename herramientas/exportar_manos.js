// Exporta las mallas de primera persona (armas en la mano, manos, mangas y escudo) usando el código original.
// Uso: node herramientas/exportar_manos.js [site] [salida]   (necesita el paquete three: el del propio juego o NODE_PATH)
const fs = require("fs"), vm = require("vm"), path = require("path");
const SITE = process.argv[2] || path.join(require("os").homedir(), "Desktop", "Viledepths", "site");
const OUT = process.argv[3] || path.join(__dirname, "..", "datos");
const THREE = require(require.resolve("three", { paths: [path.join(SITE, ".."), ...(process.env.NODE_PATH || "").split(":")] }));
const rd = (f) => fs.readFileSync(path.join(SITE, f), "utf8");
const ctx = vm.createContext({ window: {}, G: {}, console, THREE, atob });
const run = (s) => vm.runInContext(s, ctx);
run("const V3=THREE.Vector3, TAU=Math.PI*2, lerp=(a,b,t)=>a+(b-a)*t, clamp=(v,a,b)=>Math.max(a,Math.min(b,v));");
const gen = rd("gen.js");
const rn = gen.indexOf("function rng(");
run(gen.slice(rn, gen.indexOf("\n}", rn) + 2));
const h = gen.indexOf("const hash2");
run(gen.slice(h, gen.indexOf("\n};", h) + 3));
for (const f of ["models.js", "decorados.js", "arms.js"]) run(rd(f));
const gfx = rd("gfx.js");
const a = gfx.indexOf("const _m = new THREE.Matrix4()"), b = gfx.indexOf("const CGEO = {");
const consts = gfx.indexOf("const BONE = ", b);
run(gfx.slice(a, gfx.indexOf("\n};", b) + 3) + "\n" + gfx.slice(consts, gfx.indexOf(";\n", consts) + 2));
const man = rd("manos.js");
run(man.slice(0, man.indexOf("function initVM")));
run(`
HOLD.jabalinas = HOLD.jabalinas || HOLD.lanza; RAWM.jabalinas = "w_lanza";
HOLD.jabalinas = { ...HOLD.jabalinas, thrw: 1 };
var B64 = (arr) => { let s = ""; const u = new Uint8Array(arr.buffer); for (let i = 0; i < u.length; i++) s += String.fromCharCode(u[i]); return s; };
var malla = (g) => {
  if (g.index) g = g.toNonIndexed();
  const p = g.attributes.position, c = g.attributes.color, P = new Float32Array(p.count * 3), C = new Uint8Array(p.count * 3), col = new THREE.Color();
  for (let i = 0; i < p.count; i++) {
    P.set([p.getX(i), p.getY(i), p.getZ(i)], i * 3);
    col.setRGB(c.getX(i), c.getY(i), c.getZ(i)).convertLinearToSRGB();
    C.set([col.r, col.g, col.b].map((v) => Math.round(clamp(v, 0, 1) * 255)), i * 3);
  }
  return { P, C };
};
`);
const out = { armas: {}, izquierda: {}, mangas: [], fichas: {} };
const enc = (m) => ({ p: Buffer.from(m.P.buffer).toString("base64"), c: Buffer.from(m.C.buffer).toString("base64") });
const HOLD = run("HOLD");
for (const k in HOLD) {
  const H = HOLD[k];
  out.fichas[k] = H;
  if (H.book) {
    out.armas[k] = enc(run(`(()=>{const g=new Geo().mx("w_libro").build();g.rotateX(-R90);g.scale(.62,.62,.62);return malla(g)})()`));
  } else if (H.bal) {
    const bk = k === "ballesta" ? 1.22 : 1;
    out.armas[k] = enc(run(`(()=>{const g=new Geo().mx("${k === "arco" ? "w_ballestaL" : "w_ballesta"}",0,0,0,Math.PI);
      g.cyl(.011,.011,.62,6,0xd8b070,0,.085,-.46,R90);g.cone(.026,.09,4,0xeaf4fa,0,.085,-.81,-R90);
      for(const s of [-1,1])g.box(.004,.05,.1,0x4fd070,s*.02,.1,-.2,0,0,s*.8);
      const q=g.build();q.scale(${H.s * 0.9 * bk},${H.s * bk},${H.s * bk});return malla(q)})()`));
  } else {
    out.armas[k] = enc(run(`malla(holdGeo("${k}"))`));
    if (H.gyL !== undefined) out.izquierda[k] = enc(run(`malla(holdGeo("${k}",${H.gyL}))`));
  }
}
for (let c = 0; c < 5; c++) out.mangas.push(enc(run(`malla(sleeveGeo(${c}))`)));
out.escudo = enc(run("malla(shieldGeo())"));
out.aspecto = run("LOOKS");
out.manos = run("HANDS");
fs.writeFileSync(path.join(OUT, "manos.json"), JSON.stringify(out));
console.log("armas:", Object.keys(out.armas).join(" "), "| poses de mano:", Object.keys(out.manos.poses).join(" "), "| n =", out.manos.n);
