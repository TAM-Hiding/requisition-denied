# Graphical performance

Godot 4.7.2 and Jolt ran in a Linux X11 session at 960 × 540 with the Compatibility renderer. Mesa llvmpipe used three rasterizer threads. V-sync was disabled. These measurements describe this shared CPU/software-rendered environment. The Dell laptop uses a different driver, CPU and GPU and still requires an operator run.

Each launch restored the same 56-item RD-019 world (seven dispensed items, one joined assembly, one strap). Each workload warmed up for five rendered frames, then measured 32 render completions. RD-019 and frozen Shift each ran twice; Economy ran once. FPS is total sampled frames divided by elapsed wall time. Ranges show the two runs individually. Inventory and physical search include their real additional viewports. Third-person walking, Aurora and the moving crane remain live, so their camera or body poses vary during sampling.

| Workload | RD-019 FPS | Shift FPS | Economy FPS | RD-019 p95 ms | Shift p95 ms | Economy p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hall overview | 9.3–9.4 | 8.8–11.0 | 12.3 | 123–161 | 103–156 | 90 |
| Systems Chamber | 9.7–9.9 | 15.7–18.2 | 16.8 | 117–144 | 64–88 | 66 |
| Populated fabrication bench | 6.5–8.6 | 10.7–12.3 | 14.1 | 159–195 | 93–109 | 77 |
| Active Aurora | 6.1–7.6 | 11.3–11.8 | 15.4 | 215–234 | 95–100 | 74 |
| Third-person walk | 6.5–7.8 | 8.2–9.1 | 13.2 | 164–205 | 131–133 | 92 |
| Operating loaded crane | 4.9–8.2 | 9.9–10.3 | 18.3 | 194–325 | 109–131 | 57 |
| Inventory inspection | 4.2–7.4 | 8.4–8.8 | 13.3 | 167–354 | 132–138 | 93 |
| Searching a loaded pouch | 4.8–6.8 | 8.8–10.1 | 13.6 | 214–336 | 112–157 | 88 |

## Rendering and simulation

Draw calls include all active viewports and passes. Visible primitives are the main viewport’s visible 3D primitive count. These figures answer different questions when a search or inventory viewport is open. Counts below are the mean of sampled frames and repeated runs, rounded to whole units.

| Workload | RD-019 draws | Shift draws | Economy draws | RD-019 visible primitives | Shift visible primitives | Economy visible primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hall overview | 3,592 | 1,274 | 593 | 27,436 | 50,958 | 50,958 |
| Systems Chamber | 763 | 395 | 215 | 4,604 | 14,060 | 14,060 |
| Populated fabrication bench | 1,222 | 583 | 240 | 2,614 | 18,444 | 18,444 |
| Active Aurora | 1,991 | 704 | 265 | 12,015 | 28,493 | 27,394 |
| Third-person walk | 5,161 | 2,428 | 940 | 30,118 | 57,270 | 57,892 |
| Operating loaded crane | 1,789 | 929 | 339 | 14,516 | 32,934 | 30,608 |
| Inventory inspection | 3,758 | 1,644 | 938 | 28,068 | 49,158 | 49,158 |
| Searching a loaded pouch | 3,546 | 1,236 | 723 | 28,068 | 49,158 | 49,158 |

The engine reports these main viewport render intervals and physics processing times. The “GPU” counter times software-rendered graphics commands on this machine. CPU and graphics intervals overlap and cannot be added. The raw reports include the per-workload median frame time, p95, live physics ticks and resident process size.

| Wide Hall | RD-019 | Shift | Economy |
| --- | ---: | ---: | ---: |
| Median frame (ms) | 97.5–105.2 | 89.2–118.6 | 80.1 |
| Renderer CPU (ms) | 37.8–84.9 | 24.1–46.2 | 39.9 |
| Software graphics interval (ms) | 90.3–127.2 | 84.4–126.1 | 95.2 |
| Physics processing (ms) | 2.0–2.7 | 1.7–2.5 | 4.2 |
| Process peak across sampled views (MiB) | 548–569 | 535–547 | 512 |
| Engine start to restored world (ms) | 1838–2277 | 1614–1952 | 1602 |
| File validation, construction and restoration (ms) | 354–424 | 324–355 | 294 |
| Recorded state restoration alone (ms) | 53 | 53–71 | 45 |

The first baseline pass recorded the full load interval. Its application-side restore-only interval is available in the repeat. Physics targets 60 ticks/s with a per-render catch-up limit. In slow software-rendered workloads, frame stalls can consume that limit. Check input latency and crane control on the operator’s laptop before choosing its default quality.

## Reproduce

Use a graphical session and Godot 4.7.2. Place a detached RD-019 checkout at `../rd019-reference`, then run the same driver from the RD-020 project for both paths. `metrics` skips image encoding, `images` skips the timing workloads, and `both` records both. `default` leaves RD-019 untouched. RD-020 accepts `shift`, `overcast` or `economy`. Run each timing trial in a separate process.

```sh
project=$(pwd)
reference=$(realpath ../rd019-reference)
driver="$project/tests/fixtures/visual_comparison.gd"
save="$project/tests/fixtures/rd019-world-v1.json"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=3
godot --headless --path "$reference" --import
godot --path "$reference" --script "$driver" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 -- "$save" /tmp/rd019-visual both default 32
godot --path "$project" --script "$driver" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 -- "$save" /tmp/rd020-visual both shift 32
```

[RD-019 trial 1](measurements/rd019-first.json) · [RD-019 trial 2](measurements/rd019-repeat.json) · [Shift trial 1](measurements/shift-first.json) · [Shift trial 2](measurements/shift-repeat.json) · [Economy](measurements/economy.json)
