# Independent delivery and cold restart review

Five separate Godot processes passed 219 graphical checks. A second series passed 210 headless checks. Both started from an unchanged RD-022 checkpoint regenerated with the archived implementation at commit `39fb176`. The older launcher first opened a genuine damaged RD-021 world, assembled and drove a loaded vehicle, suspended it by its two eyes, and saved from the administrative CRT. The resulting 70-entity checkpoint and its SHA-256 are retained with the regression.

| New-process action | Observation |
| --- | --- |
| Continue RD-022 | The broken negative-side bridge drive, bent generator panel with broken stud, coolant command, custom belt, wrench, fabricated rod/plate and suspended cart survived. Twelve individual flat bars, a physical skid with eight square tubes, and four loose plates shared the occupied Hall. The four plates came from the actual scrap UI quantity and delivery controls. |
| Continue full skid | Reopened all 24 new stock IDs and their exact shader oxidation offsets. Built a second cart through the rack. Removed two tubes and one loose bar. Placed one tube on the new cart, mounted it, drove laterally, and braked. The separate tube traveled 0.466 m. |
| Continue occupied transport | The seat, battery charge, bolted link count, tube on deck, six tubes on the skid, separate removed stock and original suspended assembly restored. Dismounted and assigned autonomous travel, then triggered the development recovery timer and let its background writer publish. |
| Recover development autosave | Reopened the autonomous assignment and six-tube skid with Otis dismounted. |
| Recover previous world | The earlier full eight-tube skid returned. The second cart belonged only to the later generation. Backup and recovery reads left the primary file byte-identical. |

Independent review found that the enclosure scan could keep paging as more colliders filled the bay. The corrected preflight caps this scan at four pages of 64. A fresh 211-check headless run inserted 260 separate colliders in the upper bay. The transaction rejected the request in 4 probes (3.00 ms), consumed zero identifiers and created zero stock.

The republished old actuator retained its manufacturing percentile and body mass. Save integrity was checked on publication and reopening. Cargo placement and the recovery timer used fixture setup. Driving, contact, bolt assemblies, sling forces, storage, live loading, launcher choices and the terminal transaction used the game code. Graphical terminal clicks went to the terminal viewport. Human driving feel and target-hardware frame rate require operator testing.

## Performance observations

Godot 4.7.2, Jolt, fixed 60 Hz simulation, X11 Mesa llvmpipe at 960 × 600. Each interval series discards eight warmup samples and uses the next forty. The graphical samples use the same overview of the Hall delivery pad; the complete Facility runs in both modes. CPU scheduling and other concurrent tests affect these wall times.

| Workload | Headless step median / p95 ms | Drawn frame median / p95 ms | Peak draws | Loose stock asleep/awake | Observed stock contact pairs |
| --- | ---: | ---: | ---: | ---: | ---: |
| Archived suspended cart | 3.43 / 10.32 | 264.4 / 509.5 | 1919 | 5/1 | 9 |
| Add twelve loose bars | 2.96 / 3.93 | 363.4 / 530.6 | 1955 | 17/1 | 21 |
| Add skid and eight tubes | 2.93 / 23.11 | 323.2 / 428.6 | 2090 | 26/1 | 31 |
| Add second pile of four plates | 3.01 / 3.86 | 282.8 / 361.8 | 2111 | 30/1 | 37 |
| Occupied carrier and partially unloaded skid | 5.31 / 10.37 | 375.3 / 521.6 | 2623 | 29/2 | 36 |
| Restored autonomous carrier | 8.29 / 13.82 | 335.9 / 485.3 | 2504 | 29/2 | 36 |

The sleeping count covers unfrozen independent generated stock. Contact pairs count distinct body pairs reported by Jolt across six subsequent steps after enabling per-stock contact reporting up to twelve contacts per body. Sleeping contacts can go unreported. The global Jolt activity/pair counters returned zero, so they are omitted from the table. Instrumentation runs after frame timing.

The graphical twelve-bar request used 14 probes and 25.09 ms across search and creation. The skid request used 5 probes and 7.60 ms. Graphical save plus validation/reopening took 191.3 ms for the full skid and 264.1 ms for the occupied carrier. Cold startup from driver construction through the menu and completed Facility restore took 1759 ms for the occupied world, including UI capture and scene construction. Per-phase values are in [measurements.json](measurements.json).

![Quantity controls on the development rack](delivery-quantity.webp)

![Loaded fabrication skid near the suspended vehicle](delivery-loaded-skid.webp)

![Occupied second cart carrying one delivered tube](unload-working-carrier.webp)

![Six independent tubes remain after unloading](unload-partial-skid.webp)

Run `python3 tests/validate_delivery_restart.py` from the repository root, or add `--graphics --evidence /tmp/rd022a-review` in an X11 session.
