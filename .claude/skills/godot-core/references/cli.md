# Godot command line (`godot` = `/opt/godot/godot`, 4.7.2)

Always pass `--headless` for automated runs. It implies the dummy display and audio drivers, and nothing renders.

| Goal | Command |
|---|---|
| Version | `godot --version` → `4.7.2.stable.custom_build.<hash>` |
| Import assets, build `.godot/` caches | `godot --headless --path P --import` |
| Run main scene for N frames | `godot --headless --path P --quit-after 120` |
| Run a given scene | `godot --path P res://levels/l1.tscn` (or `--scene uid://…`) |
| Run a tool script | `godot --headless --path P -s res://tools/x.gd -- user args` (script `extends SceneTree` or `MainLoop`), or `--main-loop ClassName` for a global class |
| Parse-check one script | `godot --headless --path P --check-only -s res://a.gd` (exit code 1 on errors; a script that names an autoload fails here although it is correct) |
| Export | `--export-release "<preset>" out/game.exe`, `--export-debug`, `--export-pack` (.pck/.zip), `--export-patch` (+ `--patches a.pck,b.pck`) |
| API dump | `--dump-extension-api[-with-docs]`, `--doctool <dir>`, `--gdscript-docs res://src`, `--validate-extension-api old.json` |
| Debug visuals while running | `--debug-collisions`, `--debug-paths`, `--debug-navigation`, `--debug-avoidance` |
| Local stdout debugger / breakpoints | `-d`, `-b res://p.gd:12,res://q.gd:40` |
| Deterministic capture | `--fixed-fps 60 --write-movie out.avi --quit-after 600` |
| Profiling and timing | `--profiling`, `--gpu-profile`, `--benchmark`, `--print-fps` |
| Faster or quieter test runs | `--time-scale 4`, `--max-fps 30`, `--debug-mute-audio`, `--log-file out.log` |
| Force renderer or driver | `--rendering-method forward_plus/mobile/gl_compatibility`, `--rendering-driver vulkan/d3d12/metal/opengl3` |

Read user args (after `--`) with `OS.get_cmdline_user_args()`.
To quit from a `SceneTree` script, call `quit(exit_code)`. A `MainLoop` script returns `true` from `_process()`. Use `MainLoop` when autoloads must not run.
