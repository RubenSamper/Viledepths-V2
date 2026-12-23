# Deja el proyecto listo para exportar (solo se usa al publicar, en GitHub)
import pathlib, sys

version = sys.argv[1]
p = pathlib.Path("project.godot")
lineas = [l for l in p.read_text().splitlines() if not l.startswith("file_logging/log_path")]
i = lineas.index("[application]")
lineas.insert(i + 2, f'config/version="{version}"')
p.write_text("\n".join(lineas) + "\n")
# las imágenes y fuentes que el juego lee tal cual no deben convertirse
for f in pathlib.Path("datos").rglob("*"):
    if f.suffix in (".png", ".woff2"):
        pathlib.Path(str(f) + ".import").write_text('[remap]\n\nimporter="keep"\n')
