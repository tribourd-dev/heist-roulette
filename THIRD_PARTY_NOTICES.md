# Third-party notices: offline AI for talking to NPCs

The Windows full game ships an optional offline AI stack (#383) so players can
talk to NPCs by text or voice with no internet and no paid service. It runs
entirely on the players' PCs. Licence texts are in `third_party/licenses/`, and
`tools/export.sh` copies them into `local_ai/licenses/` beside the game's `.exe`.
None of these files are committed to git except the licence texts; they are
fetched at pinned versions by `tools/fetch_local_ai.sh` (see `docs/DEPENDENCIES.md`).

| Component | Version | Where it ships | Licence | Text |
|---|---|---|---|---|
| llama.cpp (`llama-server`, ggml), Vulkan and CPU builds | b12900 | `local_ai/bin/llama-vulkan/`, `local_ai/bin/llama-cpu/` | MIT, © 2023-2026 The ggml authors | `ggml-MIT.txt` |
| whisper.cpp (`whisper-server`, `whisper-cli`, ggml) | b5907 | `local_ai/bin/whisper/` | MIT, © 2023-2026 The ggml authors | `ggml-MIT.txt` |
| LLVM OpenMP runtime (`libomp.dll`, inside the llama.cpp zips) | as bundled in b12900 | `local_ai/bin/llama-*/` | Apache-2.0 with LLVM Exceptions | `LLVM-OpenMP-LICENSE.txt` |
| Qwen3-4B, Q4_K_M GGUF | Qwen/Qwen3-4B-GGUF | `local_ai/models/Qwen3-4B-Q4_K_M.gguf` | Apache-2.0, © Alibaba Cloud (Qwen team) | `Apache-2.0.txt` |
| whisper `ggml-tiny.en` and `ggml-base.en` weights (OpenAI Whisper, converted by ggml) | ggerganov/whisper.cpp | `local_ai/models/ggml-tiny.en.bin`, `ggml-base.en.bin` | MIT, © 2022 OpenAI; conversion MIT (ggml) | `whisper-model-MIT.txt`, `ggml-MIT.txt` |
| best-tts-godot (GDScript runtime, GLSL kernels) | commit 47dee58 | inside the `.pck` (`addons/best-tts/`) | Apache-2.0, © 2026 Studio Ransom | `Apache-2.0.txt`, `best-tts-NOTICE.txt` |
| Kokoro-82M (model and 50 voice packs, repacked by best-tts) | as bundled in best-tts 47dee58 | inside the `.pck` | Apache-2.0, © hexgrad | `Apache-2.0.txt`, `best-tts-THIRD_PARTY.md` |
| misaki English lexicons (converted by best-tts) | as bundled in best-tts 47dee58 | inside the `.pck` | best-tts lists MIT; the misaki repository's LICENSE file is Apache-2.0. Both are permissive; we ship the Apache-2.0 text and best-tts's notice | `Apache-2.0.txt`, `best-tts-NOTICE.txt` |

The NPC bark clips in `assets/audio/shared/talk_*.ogg` were synthesised with
Kokoro-82M through best-tts; best-tts and Kokoro place no restriction on
synthesised audio.

