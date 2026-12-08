# Model licenses

The WWII roster (Panzer 38(t), BT-7, Panther Ausf. G, IS-2 1945 — all
provided by the project owner, raw uploads kept in git history on `main`,
commit `beb656b`) was removed for the modern-tanks overhaul. The garage
is intentionally empty until the new modern tank models are uploaded.

When new models land they will be processed the same way: meshes joined
per part group (hull / turret / gun / tracks), decimated with UVs
preserved for mobile performance, pivots baked into
`Vehicle → Tank_Turret → Tank_Gun` hierarchy, scaled to meters,
textures re-encoded to JPEG (≤1024 px), and written to `models/*.glb`.
License: supplied by the repo owner for use in this game.
