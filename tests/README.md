# Tests

Godot 4.6.3 standard:

```sh
godot --headless --editor --import --path .
godot --headless --path . --script res://tests/test_voyage.gd
godot --headless --path . -- --ui-smoke
```

The model suite exits nonzero on failure. It exercises hidden-map boundaries, drifting, measurement precision, cooldowns, action limits, battle/defense/combo mechanics, retreat, reward selection, resource exploits, terminal states, upgrades, JSON/disk round-trip and deterministic resume. Ten full seeded pilots pursue the astrolabe and return using player-available information.

UI smoke runs under an isolated save (`user://ui_smoke_v2_<process-id>.json`), includes staged battle/result fixtures, and checks one-time banking. A graphical run additionally exports charts and captures screenshots to `/tmp/salty-v2-*.png`; this is a Linux validation path. `--manual-test` opens a separate fresh save for real pointer interaction testing. Player `captain_v2.json` is never modified by these modes.

Graphical tests use a virtual Xorg display and software OpenGL. They do not establish Windows compatibility or gameplay quality. Test footage was captured from actual mouse interactions, not from the staged UI fixtures.
