# Model licenses

The current roster is built entirely from the 15 modern vehicle models
provided by the project owner (raw uploads on `main`):

- Germany: `leopard_1`, `leopard_2a4`, `leopard_2a6`
- America: `m60a3`, `sheridan`, `m10_booker`, `m2_bradley`, `m1a2`, `m109a3`
- Russia: `btr82a`, `btr4e`, `t64b`, `t64bv`, `rusart`, `t84bm`

The earlier WWII roster (Panzer 38(t), BT-7, Panther Ausf. G, IS-2 1945)
was removed for the modern-tanks overhaul; its raw uploads remain in git
history on `main` (commit `beb656b`).

All shipped models are processed the same way: meshes joined per part group
(hull / turret / gun / tracks / wheels), decimated with UVs preserved for
mobile performance, pivots baked into the
`Vehicle → Tank_Turret → Tank_Gun` hierarchy, scaled to meters, textures
re-encoded to JPEG (≤1024 px), and written to `models/*.glb`.

License: supplied by the repo owner for use in this game.
