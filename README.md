# Galactic Defenders

An original Kaiju/mech action-game project. The desktop game is also known as **Kaiju: Genesis Core**. The browser playtest is a separate lightweight adaptation rather than a Godot web export.

## Repository layout

- [godot/](godot/) — preserved Godot v9.4 project, source, original procedural models, textures and sound effects.
- [web/](web/) — Browser Playtest 0.1: static HTML, JavaScript, WebGL meshes and sound effects.
- [docs/](docs/) — game design notes, feature status, playtesting and roadmap.
- [CHANGELOG.md](CHANGELOG.md) — migration and available release history.

## Play

### Godot desktop
Install Godot 4, import `godot/project.godot`, then press F5. The original desktop project uses Forward+; a capable GPU is recommended. The original v9.4 notes say that release was not runtime tested.

### Browser
[Launch the hosted playtest](https://galactic-defenders-haven-playtest.stormfather1.chatgpt.site) (access depends on the existing Site audience), or serve the repository locally:

```sh
python -m http.server 8000 --directory web
```

Open http://localhost:8000 in a desktop browser with WebGL and a keyboard/mouse. A local server is necessary for loading the mesh JSON; do not just double-click index.html.

Controls: WASD move, Shift sprint, mouse aim, left click/Space attack, Q special, right click/E grab or throw, V camera, F/C altitude, Esc pause.

Start with **Combat Sandbox → Mech → Deploy**, or explore Human Career and Creator Trial. Creator Trial is a local testing mode, not an identity or permissions system.

## Development

Keep the desktop and browser implementations distinct. Read [design and feature status](docs/GAME_DESIGN.md) and [playtest instructions](docs/PLAYTEST.md). Changes to this public repository do not automatically deploy the existing private hosted playtest; that Site uses a separate source repository.

No open-source license has been selected by the project owner. Public visibility alone does not grant a license to reuse the game or its assets.
