# Local language profiles

The game starts with authored dialogue. Enabling enhanced dialogue permits a probe observation to start one private local inference job. A missing profile, stale result or timeout leaves the game in control of flight and player commands.

## Optional Linux installation

From the repository root, run the following as the same user who launches the game. The installer needs Python 3, HTTPS access, and Linux x86-64. The pinned prebuilt CPU runtime was released for Ubuntu x64 and verified here on Debian 13. It selects a compatible CPU backend at launch. The binary requires libcurl.so.4, GLIBC 2.34, GLIBCXX_3.4.30 and CXXABI_1.3.13. The Dell installation still needs a real launch.

```sh
python3 tools/aurora_ai/llm_install.py small
python3 tools/aurora_ai/llm.py --probe --profile small
```

For the higher-cost comparison profile substitute `medium` in both commands. Each installation verifies the GGUF, its original model license, and the upstream runtime ZIP by SHA-256 before replacing the files. Install only the desired model to minimize disk usage. No weights, shared libraries, or model services ship in Git. In the game settings, turn on enhanced dialogue and select the matching profile. Turning the setting off returns immediately to authored dialogue.

Files normally live under `$XDG_DATA_HOME/requisition-denied/aurora-ai`, falling back to `~/.local/share/requisition-denied/aurora-ai`. To move them, use the same absolute `RD_AURORA_AI_HOME` across installation, probing, and game launch. A successful probe checks the installed model matches the pinned byte length and verifies the native loader can start the expected llama.cpp version. Repeat installation to verify its complete checksum. The worker never downloads anything. If the binary fails on an incompatible Linux host, turn off enhanced dialogue and keep authored responses.

```sh
python3 tools/aurora_ai/llm_install.py small --remove
```

Removal only targets the selected model and its license. The installer removes its recorded runtime files after the final profile is removed. Voice assets, audio cache, unrelated files, saves and other profiles are outside this operation. The model installer and voice installer can be run independently.

| Component | Small profile | Medium profile |
| --- | --- | --- |
| Instruction model | Qwen3-0.6B Q4_K_M | Qwen3-1.7B Q4_K_M |
| GGUF bytes (verified) | 484,220,320 | 1,282,439,584 |
| CPU runtime | llama.cpp b6780, x86-64 | Same shared runtime |
| Model role | Low-memory opt-in prototype | Optional comparison on a faster CPU |
| Context / output budget | 1,024 / 96 tokens | Same |
| Runtime deadline | 25 s | Same |

The installed small language profile occupied **497,455,602 bytes**, including its verified license and the shared runtime. Together with the [Piper speech installation](voice.md), the measured recommended payload was **684,728,529 bytes** (685 MB decimal), before the 8 MiB audio cache. Based on the measured medium GGUF and the same runtime/license, replacing small with medium totals approximately 1.483 GB with Piper.

## Requests and authority

The worker uses Python's standard library and a local llama.cpp CLI subprocess with CPU inference, memory-mapped weights, two inference threads by default and lowered scheduling priority. It starts on demand, then exits and frees the model. It binds no port, inherits no model credentials or proxy settings, and receives no tool definitions. The game can kill the worker. Both process levels install a Linux parent-death signal and check the parent PID to close the fork race. The work order prioritizes an idle resource budget over a permanently resident model.

The prompt uses an explicit non-thinking Qwen3 chat prefix and the character specification in [llm_personality.txt](../../tools/aurora_ai/llm_personality.txt). Only bounded, quoted category, fact, activity and recent-remark text enters it. Player labels are data. The game supplies an observation ID for response correlation. The prompt excludes internal entity references, host details, and the full world state. The native decoder uses a GBNF grammar. It selects an optional observation-appropriate phrase beginning, then generates the rest of the line, or selects an explicit silence token. The wire adapter publishes silence as an empty string. The game receives exactly the following fields.

```json
{"speak":true,"dialogue":"At least, this bolt sits where it was supposed to.","mood":"neutral","observation_id":"obs-1"}
```

`speak` is boolean, silent text is empty, and a spoken line is at most 155 characters and 25 words. Mood must be neutral, curious, skeptical, pleased or concerned. The observation ID is constrained to the one supplied by the game. Malformed, overlong, contradictory, unavailable, or expired results never confer authority to change the simulation. Game-side checks handle current relevance, visible evidence, protected lore, scheduling and repeated wording. Neither constrained decoding nor keyword checks prove that a line is factually correct.

## Provenance and notices

Exact distributions, revisions, sizes, upstream license URLs and SHA-256 values are in [llm_manifest.json](../../tools/aurora_ai/llm_manifest.json). The installer is intended for direct end-user retrieval of these specific versions.

| Asset | Provenance and redistribution considerations |
| --- | --- |
| llama.cpp b6780 | The ggml authors release the engine under MIT. The binary release includes notices for curl, httplib, jsonhpp and linenoise. The installer retains these notices alongside the executable and CPU libraries. Preserve applicable notices when redistributing binaries. [Release](https://github.com/ggml-org/llama.cpp/releases/tag/b6780) |
| Original Qwen3 models | The Qwen model repositories contain the Apache License 2.0 text. The installer places the corresponding verified original license beside each GGUF. Keep the license and applicable notices and identify modifications if redistributing. [0.6B license](https://huggingface.co/Qwen/Qwen3-0.6B/blob/c1899de289a04d12100db370d81485cdf75e47ca/LICENSE) · [1.7B license](https://huggingface.co/Qwen/Qwen3-1.7B/blob/70d244cc86ccca08cf5af4e1e306ecf908b1ad5e/LICENSE) |
| Quantized GGUFs | Bartowski's pinned repositories identify their Qwen base models, quantization and calibration. These are third-party quantizations. Their repository metadata does not separately declare a license. RD does not bundle or relicense the files. The full underlying model-training corpus and calibration data rights have not been independently audited. [0.6B card](https://huggingface.co/bartowski/Qwen_Qwen3-0.6B-GGUF/tree/60b85c0e3d8fe0f6474f406922a26d12aca4550d) · [1.7B card](https://huggingface.co/bartowski/Qwen_Qwen3-1.7B-GGUF/tree/dcb19155b962dbb6389f4691a982043a8e651022) |

## Offline execution

On this Linux host a seccomp filter denied the socket, connect, socketpair, sendto and recvfrom system calls for the test controller and every descendant. An attempted socket creation failed with ENETDOWN. The normal installed worker, a fresh llama.cpp child and the verified local small profile still completed a live inference from the seated-joint observation. Its result is the concrete wire example above. Installation is the only model path that accesses the network. A separate independent kill test observed both the wrapper and native process stop after an abrupt game exit.

## Replay

[Facility evaluation cases](models-cases.json) contain the two candidates' shared inputs and intended grounding constraints, including unobserved/stale cases that the real scheduler normally suppresses before starting a worker. Cases marked “captured” carry the actual request fields recorded by the in-engine stock, fastening, chassis and crane fixture. Model-evaluation fixtures can bypass the scheduler deliberately to test the model in isolation.

```sh
python3 tools/aurora_ai/llm_eval.py docs/rd023/models-cases.json /tmp/aurora-llm.jsonl
```

A second replay applies the game's real response, evidence-word and repetition checks to the recorded model candidates. It does not rerun the attention scheduler or claim a mechanical ground-truth oracle.

```sh
godot --headless --path . --script tools/aurora_ai/llm_eval_audit.gd -- docs/rd023/models-cases.json /tmp/aurora-llm.jsonl
```

Each JSONL row retains the raw output including rejected responses, or a failure reason. Reported process time includes startup and model load. Prompt and token-generation timings come from llama.cpp. Peak resident memory is a child-process high-water mark, cumulative across each evaluation process on Linux; use a fresh invocation per profile for a profile-specific memory figure. CPU seconds sum user and system time across threads. Neither CPU execution nor the software-rendered facility trial measures a Dell laptop GPU.

See [comparative results and limitations](models-results.md).
