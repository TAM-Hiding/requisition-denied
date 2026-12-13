# Development autosave and recovery

In **Settings → Development**, select **Enable development recovery autosaves**, choose a whole interval from 1 to 60 minutes and save the settings to keep them across launches. Autosave is opt-in. The initial interval is five minutes. Existing settings and deliberate CRT saves continue to work.

| Main menu action | File in the Godot user directory | Meaning |
| --- | --- | --- |
| Continue saved world | `facility_world.json` | The most recent successful manual checkpoint. |
| Recover previous world | `facility_world.json.bak` | The preceding valid manual checkpoint, when available. |
| Recover development autosave | `facility_world.json.recovery` | The most recent successfully published development snapshot. |

The menu checks the checksum and semantic validity before offering a recovery. It shows the UTC time, room and age relative to the manual checkpoint. New checkpoints can be compared within the same second. Older files with second-resolution timestamps show a tie if their order cannot be determined. [The verified recovery menu](recovery-menu.webp) shows all three generations. Choosing the recovery opens a fresh Facility and leaves the manual files untouched. To make the recovered session the new deliberate checkpoint, use **Save Facility State** at the administrative terminal.

Recovery waits for world initialization. Active placement, climbing, transferring equipment, an active layout edit, or an unsettled crane transfer can defer capture. The first transient retry waits five seconds. Continued deferrals back off to at most one minute. Other failures wait the configured interval. The CRT checkpoint page shows the recovery status.

The main thread opens the current recovery generation and captures an independent deep copy of gameplay state. The worker hashes the open generation, encodes the copy, reads its checksum-protected temporary file, validates the decoded graph, then publishes under the existing Linux generation lock. If another writer published since capture began, the stale candidate is rejected. The previous recovery remains available if capture or validation fails. A completed recovery uses a separate destination and lock from a CRT save. Closing the scene joins an outstanding writer.

A seven-publication test loaded a real 56-entity RD-019 workshop and continued operating the pump after capture. The final accelerated headless run measured **5.86 ms median, 6.62 ms maximum** on the main thread. Background publication measured **17.57 ms median, 25.12 ms maximum**. In a seven-sample desktop run with software rendering and concurrent verification, the median capture was 10.54 ms and the slowest was 20.01 ms, enough to miss a 60 Hz frame. A busier earlier desktop run reached 60.73 ms. These measurements cover this workshop on the development host. Large assemblies can take longer. The test also verifies that both manual files stay byte-identical and that selecting recovery from the real menu restores the chosen state.

```sh
godot --headless --script tests/validate_development_recovery.gd
```
