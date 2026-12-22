# Persistent corpses and loot

Game Demo now records a defeated non-demonic enemy in its floor ledger instead of paying automatic kill gold. Dungeon Demo keeps its original arena reward behavior.

- The corpse is created at the actual death position, keyed by its stable enemy ID. The three existing enemy art families supply ground-reprojected native prone frames in eight headings; no new enemy design, AI or spawn distribution is introduced. They have no combat hitbox or artificial light blocker.
- The independent seeded drop stream stores both the exact reward dictionary and its equipment condition at death. Bandits/reanimated humanoids may carry weapons, armor, shields, food and coins; beasts sometimes carry raw meat and deeper gems; cultists/possessed may carry small goods. These are deliberately provisional tables, not yet individual enemy loadouts or recipe-gated harvesting. Demons disperse without loot.
- The gold pulsing ground ring + vertical stem is native-grid art in the post-light viewport, so it remains visible in full shadow. Unusually valuable gems use red. Opaque walls and the active camera still limit the cue. Broken containers and unsearched deep explorer remains share it.
- Approach and press F to collect the saved record only once. The body persists after collecting, leaving no repeated prompt or marker. A unique item not already owned receives its stored worn condition. An owned item is never overwritten; a duplicate converts to a condition-adjusted small amount of gold (possibly zero). 
- Existing floor records, visited/unvisited theme selection, destroyed props, opened caches, fixtures, combat state and surveyed areas survive transitions. The floor also records admin-spawned enemies. Direct Navigation/stage transitions snapshot the active floor before freeing it, guarded by its actual run/inventory identity. Unsettled blood and textured debris become saved ground marks without GPU readback; snapshots retain the existing bounded 4,800-mark budget. A legacy dead actor record can acquire a visible corpse but not a second kill reward.

[Native existing-enemy corpse sheet](enemy-corpse-preview.png)

## Ownership and regression
- `expedition/corpse_loot.gd` defines deterministic drop tables and atlas cells.
- `expedition/floor.gd` owns the death/loot ledger, light-independent marker list and actor/ground snapshot.
- `expedition/expedition.gd` owns transactional loot claims and stage transitions.
- `overlay.gd` draws the native post-light marker; `painting.gd` renders bodies and snapshots active fragments.

    python asset_sources/dungeon_props/bake_corpses.py
    godot --headless --path abbey4 --script res://tools/corpse_loot_test.gd
    godot --headless --path abbey4 --script res://tools/corpse_loot_test.gd -- resume

Use the same isolated Godot data directory for the two regression invocations. The audit covers actual weapon hits, F interaction, marker visibility/occlusion, native prone atlas, deterministic rewards, condition preservation, admin spawns, direct stage transitions, floor state, demons, legacy migration and fresh-process resume (26 + 6 assertions). Full gameplay GPU visuals are a separate check.
