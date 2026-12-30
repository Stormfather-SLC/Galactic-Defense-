# Galactic Defenders — design and implementation status

This is a project-history snapshot, not a promise that every listed design is already coded.

## Core lore and design

- The original Genesis Core came from Earth's core; ancient civilization power is central to the story.
- Four main cities: Haven, Ironreach, Ashfall and Last Bastion. Equal access to professions is intended.
- Humans begin with a job, earn resources, unlock mechs, and develop personal skill trees. Kaiju transformations consume a character slot; cyborg transformation is intended to be irreversible. Ten character slots are planned.
- The twenty research modules are Sentinel, Blademaster, Lifekeeper, Sage Spawn, Vanguard, Stormcaller, Pyromancer, Cryoguard, Earthshaper, Lightbringer, Shadow Stalker, Pulse Runner, Ironclad, Thunder Knight, Gravity Weaver, Phase Walker, Arc Engineer, Ocean Warden, Solar Knight and Starforged. Individual module combinations are possible; combining all twenty is intended to unlock Chameleon. A separate hidden twenty-first skill tree is planned.
- The Beginning of Time: white-robed creator character, starts in Haven, created the Genesis Core, uses the Eclipse Scythe and gravity, cosmic, life and death powers.
- Eternal Fortress: creator-exclusive mobile headquarters with mech manufacturing and rare materials. Void Sovereign: dragon/undergod. Both creator fusions should yield Ascended Void Sovereign; authorization and scarcity rules still require implementation.
- Land, ocean, air and eventual space combat; wave defense, destruction, fallen-unit shields, NPC allies, roguelike elements, secret quests, Mokai juices, Voraxis and Omegasynth are part of the wider concept.

## Browser Playtest 0.1 (implemented in code)

- Four compact arena variants, nine standard playable forms plus creator trial, WASD, mouse aim and first/third-person camera.
- Basic attacks, special abilities, energy, health, enemy waves, AI allies, destructible buildings, fallen-unit shields and throwing.
- Career wages and unlocks within a session, twenty cyborg module purchases and local exclusive fusion tests.
- Reuses selected Godot procedural meshes and sound effects; simplified visuals and physics.

## Not yet complete

- Full-scale connected world, space progression, complete story quests, persistent ten-slot characters and saves.
- Full personal skill trees and hidden 21st tree, NPC professions, robust economy, persistent career.
- Multiplayer, actual creator authentication/authorization, per-server secret-quest exclusivity and irreversible character conversions.
- Deep mech construction and creator-only manufacturing, advanced creature behavior and realistic destruction/animation.
- Controller support, remapping, cross-device validation, performance tuning, comprehensive gameplay and regression tests.

The Godot source includes additional systems and world features; its exact behavior is not asserted until it is run and tested. The original source is retained unchanged.
