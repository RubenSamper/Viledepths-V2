#!/bin/sh
# Instalador de Viledepths para Linux: no necesita permisos de administrador.
set -e
DIR="$HOME/.local/share/viledepths-juego"
APPS="$HOME/.local/share/applications"
mkdir -p "$DIR" "$APPS"
INICIO=$(awk '/^__DATOS__$/ { print NR + 1; exit }' "$0")
tail -n +"$INICIO" "$0" | tar -xz -C "$DIR" --unlink-first
chmod +x "$DIR/Viledepths.x86_64"
cat > "$APPS/viledepths.desktop" <<FIN
[Desktop Entry]
Type=Application
Name=Viledepths
Exec="$DIR/Viledepths.x86_64"
Icon=$DIR/icon.svg
Categories=Game;
Terminal=false
FIN
echo "Viledepths instalado. Búscalo en el menú de aplicaciones."
exit 0
__DATOS__
