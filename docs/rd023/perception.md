# Aurora’s observations and world memory

Aurora’s flight controller owns her destinations, thrust, investigations and attention. The perception node listens to the same physical world while she flies or waits. It can submit an opportunity to the dialogue scheduler. It cannot move Aurora, invoke a tool or issue a vehicle command.

## Event catalog

| Opportunity | Evidence accepted |
| --- | --- |
| Structural stock, vehicle module, wheel or battery delivered | The stock terminal successfully delivered the article. A saved article reconstructed by the loader does not trigger delivery. |
| Uni-Bolt installed, workpiece anchored, fastener broken | The final joint installation succeeded or a fastener failed. The witness point is the bore. Anchoring requires an actual fixed endpoint. The manual service-panel break also supplies a witness point. |
| Vehicle seen, moving, overturned | A commissioned chassis has a cluster and at least two wheels. Optics must see its cluster or a wheel. The movement threshold is 0.40 m/s across the floor. The tip classifier requires agreement among two to four sampled wheel mounts. A sideways control cluster alone cannot trigger it. Mixed wheel orientations can leave a tip unclassified. |
| Crane travelling, suspended load rising | A moving bridge or trolley passes the 0.20 m/s threshold, or the hook and its connected load are both rising above 0.10 m/s. The relevant equipment must be visible. |
| Crane failure, completed maintenance | A qualifying end-stop event supplies a physical location. Aurora can see the disturbance or hear an unidentified sound. The private service journal, failed part names and fault analysis stay outside the observation. Successful repair is observable at the service cabinet. |
| Generator startup, cover removal | The generator changed its operating command or the cover physically left its mount. Hidden mechanical integrity and internal inventory are excluded. |
| Hammer impact, open container or locker | The actual impact, access, or door interaction supplies a point. Audible but occluded activity yields a generic sound with no object identity. Container searches expose only the opening. |
| Displacement, Otis idle, independent investigation | Aurora feels her own collision recovery. Idle requires 45 seconds of continuous optical samples with Otis in place. Arrival near the accepted investigation goal can register an exterior inspection. |

The stock, fabrication and repair paths publish events on successful operations. Periodic sensing runs at 1 Hz. Space queries use the optical gimbal, an 11 m range, about a 198° full field, a same-room test and a collision ray. An occluded audible event can reach 8 m within the same room. The listener accepts at most 16 candidate event checks in a physics frame. The vehicle sampler rotates through up to three commissioned chassis per sample. Ordinary driving still uses the existing wheel controller.

## Facts and inference

The immediate buffer holds 32 observations for at most 180 simulation seconds. Each entry carries a unique opportunity ID, catalog fact, source, room, stable entity identity where available, significance and recurrence. Generated lines have no insertion path into this buffer. Labels and player-written names do not supply facts.

Session memory retains at most 16 category/entity/room records. Counts saturate at 255. Relevance and recency decide eviction, with a 120-second advantage per significance level. Each record expires after 3,600 simulation seconds without a repeat. The first, second and fourth occurrence may create a dialogue opportunity; later occurrences still update observed frequency. The scheduler may decline any opportunity. A fast burst of bolts on different parts can generate multiple evidence records. Its topic cooldown limits commentary across the entire burst.

Recent wheel delivery, a successful fastening and either battery delivery or a visible chassis support the explicit inference of vehicle construction. Cover removal and generator startup support an inference of servicing. Both use only evidence Aurora collected in the same room within three minutes. A remembered event remains historical. Present-tense vehicle motion and orientation, crane travel, rising load and idle are rechecked before delayed speech. General opportunities expire after 12 simulation seconds or a room change.

## Save and restoration

The existing world checkpoint holds the 16 factual records, their age in simulation seconds and a separate bounded dialogue history and cooldown table. Restoring a world with missing entities drops the affected references. Starting another world creates fresh memory. There is no external character journal and no model output is promoted to a fact. Immediate opportunities, query jobs and partial audio are transient. Recognition of a wheel or a repeated incident can survive Continue without replaying yesterday’s line.

Run `python3 tests/validate_aurora_memory_restart.py` to exercise four independent Godot processes with isolated user data. They use the stock terminal, actual Uni-Bolt and main-menu save/Continue machinery, exercise physical occlusion and sound, reject invalid evidence, and compare the restored Facility against a fresh world and an archived pre-cognition checkpoint. The short machinery checks set real body/axis velocities to isolate visibility and stale-result handling. The graphical playtest covers operated equipment.
