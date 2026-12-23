# Viledepths en Godot: estado del port

Abrir `project.godot` con Godot 4.8. El juego web original no se ha modificado.
Los datos salen del original: `node herramientas/exportar.js`.

Autopruebas (abrir la escena y ejecutarla con F6): `prueba.tscn`, `prueba_armas.tscn`,
`prueba_trampas.tscn`, `prueba_botin.tscn`, `prueba_ia.tscn`, `prueba_meta.tscn`, `prueba_horda.tscn`,
`prueba_sonido.tscn`, `prueba_paneles.tscn`, `prueba_manos.tscn`, `prueba_opciones.tscn`, `prueba_visual.tscn`, `prueba_clics.tscn` (clics reales con cada arma)
(guarda capturas en `registro/capturas`).
Comprueban que no haya errores; el aspecto visual hay que mirarlo jugando.
Las mallas de manos y armas salen de `node herramientas/exportar_manos.js`.

Marcas: [x] portado · [~] portado en parte · [ ] pendiente

## Mazmorra (gen.js, gfx.js, peligros.js, trampas.js)
- [x] Generador determinista (formas de sala, pasillos, puertas, colisiones, antorchas)
- [x] 9 zonas con su luz, niebla y colores
- [~] Construcción 3D: suelo, muros, techo, columnas, muebles, antorchas, rejas (sin las texturas procedurales originales)
- [x] Trampas: pinchos, fosos, dardos, péndulo, fuego, guillotina
- [x] Lava (Forja) y gas (Ciénaga)
- [ ] Paisaje exterior: cielo, montañas, árboles, plantas, pájaros
- [ ] Segunda planta / galerías (desactivada también en el original)

## Jugador
- [x] Moverse, saltar, esquivar, aguante, maná, frascos, cambiar de arma, vidas
- [x] Tandas de golpes, remate, bloqueo y contragolpe
- [~] Habilidades de clase (R): efecto en daño y estado, sin efectos visuales
- [x] Las 30 armas con su clic derecho y las pasivas de clase (efectos visuales simples)
- [x] Manos y armas en primera persona con sus posturas y movimientos (manos.js), estela del tajo
- [x] Estelas que siguen al arma, giro del cuerpo, balanceo al andar, ancla, disco, grimorio y geoda
- [x] Rocas de armadura de la Geoda
- [~] Efectos visuales: partículas, golpes, muertes y clic izq./der. de las armas hechos; faltan los de la habilidad de clase (R) y afinar en pantalla

## Enemigos
- [~] 21 tipos, con sus modelos y animaciones: melee, salto, a distancia, golpe en área, caída, bomba, apoyo
- [~] Élites (vida, velocidad, acorazado, volátil, regeneración)
- [x] IA de grupo (huecos y turnos), rodeo de obstáculos, ataques en área, teletransporte, invocar, Plañidera
- [x] Fases de jefe: orbes, ondas saltables, lluvia, invocaciones
- [ ] Cinemáticas (cine.js) y transparencia fina de la Sombra

## Progresión
- [x] Nivel y dones
- [x] Cofres, rarezas, afijos, equipo y legendarios (de «Relicario compartido» falta la cura a compañeros: es multijugador)
- [x] Mercader, huesero, altar, estatua y salas de evento
- [x] Huesos, reliquias, logros, dificultades, final y guardado de partida
- [ ] Perfiles

## Modos y sistemas
- [x] Horda (20 oleadas)
- [x] Armería de práctica (P en el título)
- [ ] Multijugador (hasta 4), caídas y revivir compañeros (mantener E)

## Interfaz y sonido
- [~] Título con clase y dificultad, HUD, cartas de dones, pausa, fin
- [x] Mapa (M) y panel de personaje (C)
- [x] Opciones (O): volumen, música, sensibilidad y teclas
- [ ] Guía, historia, novedades
- [x] Efectos, voces de enemigos, pasos y ambiente por zona
- [~] Música: generada de nuevo en tres capas, más sencilla que la original
- [ ] Partículas y efectos, filtros VHS/PS1
- [x] Mando
- [ ] Inglés, controles táctiles
- [ ] Exportar (Windows y AppImage) y actualizaciones automáticas
