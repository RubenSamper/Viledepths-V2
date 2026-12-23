// Convierte los datos y recursos del juego web (site/) a godot/datos/.  Uso: node herramientas/exportar.js
const fs = require("fs"), vm = require("vm"), path = require("path");
const SITE = process.argv[2] || path.join(require("os").homedir(), "Desktop", "Viledepths", "site");
const OUT = process.argv[3] || path.join(__dirname, "..", "datos");
fs.mkdirSync(path.join(OUT, "fuentes"), { recursive: true });
const rd = (f) => fs.readFileSync(path.join(SITE, f), "utf8");
const save = (n, o) => fs.writeFileSync(path.join(OUT, n + ".json"), JSON.stringify(o));
const ctx = vm.createContext({ window: {}, G: {}, console });
const get = (e) => vm.runInContext(e, ctx);
vm.runInContext(rd("data.js"), ctx);
vm.runInContext(rd("gen.js"), ctx);
// peligros.js añade las zonas Forja y Ciénaga (plantas 7 y 8)
const pel = rd("peligros.js");
vm.runInContext(pel.slice(0, pel.indexOf("// ---------- generación")), ctx);
save("juego", get("({ET,WP,CLS,BOONS,ELITE,RAR,AFX,META,BOSSK,BIOMES,BSEQ,DIFS,MUTS,FN1,FN2,SHAPES,LOWH})"));
for (const f of ["models.js", "decorados.js", "arms.js"]) vm.runInContext(rd(f), ctx);
save("modelos", get("MX"));
vm.runInContext(rd("monsters.js"), ctx);
const gfx = rd("gfx.js");
const block = (name) => { const a = gfx.indexOf("const " + name + " = {"); return gfx.slice(a, gfx.indexOf("\n};", a) + 3); };
vm.runInContext(block("MONS") + block("SKINS") + gfx.slice(gfx.indexOf("SKINS.aliado0"), gfx.indexOf("const heroEyes")), ctx);
vm.runInContext(rd("aves.js"), ctx);
const extra = gfx.match(/^MONS\.\w+ = \{[\s\S]*?\};/gm) || [];
for (const e of extra) vm.runInContext(e, ctx);
save("monstruos", { MON: get("MON"), MONS: get("MONS"), SKINS: get("SKINS") });
vm.runInContext(rd("rigs.js"), ctx);
save("esqueletos", get("RIG"));
for (const f of ["sounds.js", "sounds2.js"]) vm.runInContext(rd(f), ctx);
save("sonidos", Object.assign({}, get("SND"), get("SND2")));
let n = 0;
for (const m of rd("fonts.css").matchAll(/@font-face\s*\{[\s\S]*?\}/g)) {
  const fam = (m[0].match(/font-family:\s*["']?([^"';]+)/) || [])[1];
  const b = (m[0].match(/base64,([A-Za-z0-9+/=]+)/) || [])[1];
  if (b) fs.writeFileSync(path.join(OUT, "fuentes", fam.replace(/\s/g, "") + "_" + n++ + ".woff2"), Buffer.from(b, "base64"));
}
console.log("Datos exportados en", OUT);
