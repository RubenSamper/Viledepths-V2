<div align="center">

# Viledepths

**A dark fantasy first-person dungeon roguelite, playable solo or online with up to 3 friends.**

Descend floor by floor beneath a burned abbey, choose boons between fights, loot chests and bring down the Lords of the Night before your last candle goes out.

[**Download the latest release**](https://github.com/RubenSamper/Viledepths-V2/releases/latest)

</div>

> This is the **Godot version** of Viledepths. The original web and Electron version lives in [RubenSamper/Viledepths](https://github.com/RubenSamper/Viledepths). The in-game text is in Spanish.

---

## Table of Contents

- [Download and Install](#download-and-install)
- [How to Play](#how-to-play)
- [Features](#features)
- [Classes](#classes)
- [Controls](#controls)
- [Playing with Friends](#playing-with-friends)
- [Your Progress](#your-progress)
- [Running from Source](#running-from-source)
- [Publishing a New Version](#publishing-a-new-version)
- [Credits and Licenses](#credits-and-licenses)

## Download and Install

Get the file for your system from [Releases](https://github.com/RubenSamper/Viledepths-V2/releases/latest).

**Windows**

1. Download `Viledepths-windows-setup.exe` and open it. No administrator permissions are needed.
2. Windows may say it protected your PC, because the installer is not signed. Click **More info → Run anyway**.

**Linux (x86_64)**

1. Download `Viledepths-linux-install.run`.
2. Run it from the folder where you saved it:

```bash
sh Viledepths-linux-install.run
```

Then look for Viledepths in your applications menu.

**Updates:** the installed game checks for a new release when it starts, downloads it and installs it once you are in the main menu and not in a room.

## How to Play

Dungeons are randomly generated. Enter a room, the gates close, and they stay shut until every enemy is dead. Clear rooms to earn **boons** that change the way you fight, open chests, buy from the merchant and improve your weapons at the altar.

There are **nine floors** before the Sleepless King. After that, no floor is the last. When you die you keep the **bones** you collected, and you spend them on permanent **relics**.

The first time you open the game it asks for your name. **It is permanent and cannot be changed**, so choose it carefully.

## Features

- **Dungeon mode:** nine floors with locked rooms, traps, chests, merchants, altars and bosses with several phases.
- **Horde mode:** waves of enemies on a single battlefield.
- **5 classes and 31 weapons**, each weapon with its own right-click ability.
- **66 boons** and equipment with different rarities, including cursed and legendary items.
- **21 enemy types**, elite modifiers and **5 difficulty levels**.
- **Online co-op for up to 4 players**, with difficulty that scales with the party, reviving fallen teammates and a spectator camera while you are down.
- **Relics, achievements**, character colors, a full map and a weapon testing mode.
- **Keyboard and mouse or gamepad.** Runs in full screen by default.

## Classes

| Class | Class ability (R) | Weapons |
|---|---|---|
| **Templar** | **Judgment:** a burst of light that stuns nearby enemies, heals you and protects you. | Sword and Shield · Vigil Banner · Spear and Shield · Greatsword · Mace and Shield · Warhammer |
| **Hunter** | **Shadow:** enemies lose sight of you, you run faster and every hit is critical. | Crossbow · Dual Daggers · Javelins · Sickle · Reaper Disc · Throwing Knives |
| **Heretic** | **Meteor:** fire falls from the sky where you aim. | Fire · Healing Light · Void Orb · Frost · Stone Core · Electricity · Arcane Staff |
| **Barbarian** | **Roar:** stuns nearby enemies and makes you stronger, faster and tougher. | Twin Axes · Throwing Axes · Chain Anchor · Two-Handed Axe · Broadsword · Bone Club |
| **Necromancer** | **Soul Reap:** tears the souls from nearby enemies and heals you for each one. | Skulls · Scythe · Grimoire · Life Drain · Bat Staff · Grave Staff |

## Controls

Movement and action keys can be changed under **Options → Controls** (*Opciones → Teclas*).

| Action | Keyboard and mouse |
|---|---|
| Move / Look | `W` `A` `S` `D` / Mouse |
| Attack / Weapon ability | Left click / Right click |
| Class ability | `R` |
| Switch weapon | `Q` |
| Dodge | `Shift` |
| Jump | `Space` |
| Use, open, revive a teammate | `E` |
| Drink a flask | `F` |
| Accept going to the next floor (co-op) | Hold `X` for 1 second |
| Statistics, equipment and party | `C` |
| Map | `M` |
| Pause | `P` or `Esc` |
| Full screen on / off | `F11` |

## Playing with Friends

Everyone needs the same version of the game.

**Host**

1. Choose **Jugar con amigos → Crear sala**.
2. Wait for the invitation link and copy it with **Copiar enlace**. The first time, the game downloads Cloudflare's `cloudflared` to create it.
3. Send the link to your friends, pick a character and start playing. They can join at any time.

**Guests**

1. Choose **Jugar con amigos → Unirse**.
2. Paste the link and press **Conectar**.
3. Pick a character and join the game.

The link changes every time, so always send the new one. On the same Wi-Fi network you can also use the local address and room code shown on the host's screen.

## Your Progress

Your name, bones, relics and achievements are saved on your computer in `progreso.json`, outside the game folder, so updates do not delete them:

- **Linux:** `~/.local/share/godot/app_userdata/Viledepths/`
- **Windows:** `%APPDATA%\Godot\app_userdata\Viledepths\`

In co-op, the host also keeps a copy of each guest's progress and sends it back if it is newer than theirs. A co-op run in progress is not saved.

## Running from Source

1. Install [Godot 4.8](https://godotengine.org/download).
2. Clone the repository and open `project.godot`:

```bash
git clone https://github.com/RubenSamper/Viledepths-V2.git
```

3. Press **F5**.

| Folder | Contents |
|---|---|
| `scripts/` | Game code (GDScript) |
| `datos/` | Classes, weapons, enemies, models, sounds, textures and fonts |
| `efectos_efk/`, `addons/effekseer/` | Visual effects and the plugin that plays them |
| `instalador/` | Windows and Linux installers |
| `.github/workflows/` | Builds and publishes each release |

## Publishing a New Version

Pushing a version tag makes GitHub Actions build both installers and publish a release:

```bash
git add .
git commit -m "Describe your changes"
git push
git tag v1.0.3        # use the next number
git push origin v1.0.3
```

Follow the build in the **Actions** tab. Installed games pick up the new release on their next start.

## Credits and Licenses

**Code, design and direction:** Rubén Samper. © 2026. **All rights reserved.** See [`LICENSE`](LICENSE).

The game uses third-party assets and software, each under its own license, including Godot Engine (MIT), Effekseer (MIT), LibreQuake (BSD-3-Clause), KayKit and Kenney (CC0), game-icons.net (CC BY 3.0) and the Grenze fonts (SIL OFL 1.1). The full list is in [`LICENCIAS.txt`](LICENCIAS.txt).

**Author:** [Rubén Samper](https://github.com/RubenSamper)
