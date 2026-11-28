# Victory AMD Megafork

Victory AMD Megafork is an experimental Windows compatibility layer for user-supplied Xbox Series X|S titles, tuned for budget AMD RDNA 2 PCs. The reference machine is an 8 GB Radeon of the RX 6000 class, a four-core/eight-thread CPU, and 16 GB of RAM — the configuration this fork's defaults are measured and chosen for. It combines Belobug's AMD renderer and texture fixes with selected changes from other VIctory branches.

[Agent setup guide](AGENTS.md) · [Testing guide](AMD-TESTING.md) · [Contributors and credits](CONTRIBUTORS.md) · [Original Belobug documentation](README.belobug.md) · [NVIDIA megafork](https://github.com/rorodev6/victory-nvidia-megafork)

## What has been combined

| Project | What it contributes |
| --- | --- |
| [Marvisak / VIctory](https://github.com/Marvisak/VIctory) | The Xbox runtime, Direct3D 12 renderer, and shader translator. |
| [Belobug / VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD) | The AMD base at [cd8dfc0](https://github.com/Belobug/VIctory-Belobug-AMD/commit/cd8dfc0), including the texture submission-order fix. |
| [DexNom / VIctory](https://github.com/DexNom/VIctory) | The experimental PC FidelityFX integration carried through Belobug. |
| [fxceless / victory-fork](https://github.com/fxceless/victory-fork) | [Filip722's pipeline job recovery](https://github.com/fxceless/victory-fork/pull/1353) wakes waiting work after a Rust panic. [domints' Agility SDK support](https://github.com/fxceless/victory-fork/pull/402) supplies the Windows 10 runtime. |
| [rorodev6 / victory](https://github.com/rorodev6/victory) | The [Windows 10 adaptation](https://github.com/rorodev6/victory/commit/bdd68c2), Radeon launch profiles, and shared benchmark guide. |

Cool Fox (codec_d), [AvatarManz](https://github.com/avatarmanz/VIctory-7900XTX), [Geckomacabre](https://github.com/Geckomacabre/vx-layer), [HrHd](https://github.com/HrHd/victory-fork), and [shadowdog00](https://github.com/shadowdog00) are references for the [integration queue](AMD-TESTING.md#integration-queue). See the [Git history](https://github.com/rorodev6/victory-megafork-amd/graphs/contributors) for commit authors.

## Requirements

- Windows 11 x64 or Windows 10 22H2 x64 (build 19045) for the Windows 10 setup below. Run `winver` to check the version.
- An x64 CPU with AVX2 and a Direct3D 12 GPU with Shader Model 6.6 and mesh shader support. Use a current driver that supports your GPU and Windows version.
- Rust via rustup, the MSVC C++ build tools, and a Windows SDK. Cargo selects the Rust version pinned by the repository.
- Your own title files in a folder outside the clone. Keep local configuration, game files, generated shader caches, and saves out of Git.

## Tuned defaults for budget RDNA 2 machines

This build applies the following by default — chosen and measured on the reference machine (see the benchmarks below). Every one of them is a switch:

| Default | What it does | Switch |
| --- | --- | --- |
| **Series S (1280x720) console profile** | The title sees a Series S: its 720p settings and smaller memory budgets, which an 8 GB RDNA 2 card runs with room to spare. | `--console series-x` / `-Profile Fsr4K` |
| **Ray tracing off** | The title's acceleration-structure builder stays off; its rays find nothing, and the indirect light is replaced by an estimate worked out from the frame (`VICTORY_AMBIENT=0.8` in the launcher). | `-RayTracing`, `VICTORY_AMBIENT` |
| **Screen-probe resolve skipped at RT-off** | The title's `CS_ScreenProbes_TemporalResolve` pass is left out where the stand-in serves: its whole output is written over, so the program only costs the card its work. Base ambient lighting stays. | `VICTORY_AMBIENT_RESOLVE_RUN=1` |
| **VRAM budget cap 6.75 GiB (6912 MB)** | The layer counts at most 6.75 GiB of the card's own memory as its budget: idle copies go sooner and the top of what is in use stays where the driver keeps its headroom, so an 8 GB card is not run into a device reset (TDR). | `VICTORY_VRAM_BUDGET_MB=<MB>` (0: the system's figure) |
| **60 a second minimum pace** | The console's 30 FPS ceiling is raised: the frame clock paces at least at 60 a second and the title is told the matching rate, so its own limiter follows. The pacing is safe on slow frames — a wait that has outlived its tick ends at once, with no added load. | `VICTORY_TITLE_FPS=off`, `VICTORY_FRAME_INTERVAL_MS=<ms>` |
| **Compact thread pools on ≤8 threads** | On a CPU of at most eight logical threads: 3 list-translation threads, 2 pipeline workers (below normal priority), 2+2 descriptor threads, 2 under-copy threads, and the background copy workers (landing, relay) below normal priority — so the title's own recording threads and the video driver keep the four physical cores. | `VICTORY_THIN_THREADS`, `VICTORY_PIPELINE_WORKERS`, `VICTORY_VIEW_THREADS`, `VICTORY_UNDER_THREADS`, `VICTORY_LAND_THREADS` |
| **50 ms pipeline wait budget** | A draw whose pipeline is not ready waits at most 50 ms of a frame (half a second on larger machines): the draw is dropped and retried on a later frame instead of stalling the frame. | `VICTORY_PIPELINE_WAIT_MS` |
| **FSR 3 on RDNA 2** | The Fsr4K profile accepts FidelityFX 3.x upscalers beside 4.1.2: FSR 4's machine learners need RDNA 4, so an RDNA 2 card gets FSR 3. | `-Fsr4K -FidelityFxDir <dir>` |

The pipeline workers run below the title's own threads, and 3 of the 8 threads of a four-core CPU are never taken by the layer at once: the whole layer is sized to stay out of the way of the title, the driver, and the system.

## Measured on the reference machine

Offline benchmarks shipped with the repository — no title files needed. Release build with `-C target-cpu=native`, Windows 11, Radeon RX 6600 8 GB, Core i3-12100F (4C/8T), 16 GB DDR4:

| Benchmark | What it measures | Result |
| --- | --- | --- |
| `indirect::bench` — one record at a time (the safeguard) | The frame's 3,200 one-record indirect draws, as a gameplay frame holds | GPU 10.53 ms, recording 4.30 ms — about 14.8 ms of the frame |
| `indirect::bench` — windows of 32 (`VICTORY_INDIRECT_WINDOW=1`) | The same 3,200 draws | GPU 0.96 ms, recording 0.21 ms — **10.9x less GPU time** |
| `texture_checks_per_submission` | blake3 hashing of 48 textures of 4 MiB, with and without the per-submission dedupe | ~3.5 GB/s on one thread; the dedupe saves **12.8x** |
| `guard_runs` (victory-shader) | Shader structurisation, one thread | 20–85 µs a synthetic program |
| `texture_layout_bench` (victory-formats) | Texture layout computation on the upload path | 0.4–0.6 µs a layout |

Run them yourself:

```powershell
cargo test -p victory-gpu --release --lib indirect::bench -- --ignored --nocapture
cargo test -p victory-gpu --release --lib texture_checks -- --ignored --nocapture
cargo bench -p victory-shader --bench guard_runs
cargo run --release -p victory-formats --example texture_layout_bench
```

What the numbers say for this class of machine: at 720p with ray tracing off, the GPU has headroom — a 3D city scene is bounded by the layer's CPU work (translation, submission, copies). Expect title pacing in the low tens of frames a second in demanding 3D scenes, with the [testing guide](AMD-TESTING.md)'s method telling the CPU side from the GPU side on your own machine.

## Build and first launch

Set the local paths in `victory.toml` before launching.

```powershell
Set-Location victory-megafork-amd
Copy-Item .\victory.example.toml .\victory.toml   # then set [paths].game_dir to YOUR files
```

On Windows 10, follow the [SDK setup](#windows-10-setup) first. For the build all measurements are of:

```powershell
cargo build --locked --profile diag -p victory --features diagnostics
.\scripts\play-amd.ps1 -Exe 'D:\Games\Example\game.exe' -Profile Stable
```

For playing, the release build with the CPU's own instruction set:

```powershell
$env:RUSTFLAGS = "-C target-cpu=native"
cargo build --locked --release -p victory
.\scripts\play-amd.ps1 -Exe 'D:\Games\Example\game.exe' -Profile Performance -Build release
```

Before launching, check the path with `Test-Path -LiteralPath 'D:\Games\Example\game.exe' -PathType Leaf`. The launcher expects the build it names: `-Build release` for `target\release`, `-Build diag` (the default) for `target\diag`.

## Windows 10 setup

Windows 10's built-in Direct3D 12 runtime can stop at Shader Model 6.5. Victory needs Shader Model 6.6 to use direct descriptor heap indexing. The Windows 10 build uses Microsoft's app-local [D3D12 Agility SDK](https://devblogs.microsoft.com/directx/gettingstarted-dx12agility/).

From the repository root, install the SDK before building the executable:

```powershell
cargo xtask agility
cargo build --locked --profile diag -p victory --features diagnostics
.\target\diag\victory.exe config
```

`cargo xtask agility` downloads `Microsoft.Direct3D.D3D12` 1.620.2 from NuGet, checks its SHA-512, and extracts the x64 DLLs into `target\diag\D3D12\` and the corresponding `debug` and `release` folders. It requires an internet connection on the first run. The DLLs stay in the build directory. No administrator access is needed.

Check that `victory.exe config` reports `app-local SDK 620` and shows the path to `D3D12Core.dll`. If you move the executable, move its `D3D12` folder with it. An existing executable needs a rebuild after installing the SDK. On Windows 11 the SDK step is optional. If the DLL disappears from a build directory, rebuild before starting the executable from that directory again.

The Agility SDK build path has been checked on Windows 11. In-game validation on Windows 10 is pending. The Agility SDK still requires GPU and driver support for the features above.

## Radeon launch profiles

| Profile | Output and settings | When to use it |
| --- | --- | --- |
| **Stable** | Series S with Belobug's conservative settings and synchronized texture reads. | First launch and checks for black faces, missing surfaces, or device errors. |
| **Performance** | Series S with faster submission settings. The launcher keeps texture waits and the indirect draw safeguard; both opt out through `-More` (the offline indirect bench measured the window ten times cheaper a frame on the reference card). | Compare with Stable on the same scene after the shader cache has warmed. |
| **Fsr4K** | Series X with the PC FidelityFX DX12 upscaler. Performance mode requests 1080p input and 4K output. | Evaluate the 4K result separately on hardware with headroom. |

Optional experiments, one at a time, each on the watch for artefacts and device errors:

```powershell
# The indirect window: measured 10.9x less GPU time than the per-record safeguard
.\scripts\play-amd.ps1 -Exe 'D:\Games\Example\game.exe' -Profile Performance -Build release -More @{VICTORY_INDIRECT_WINDOW='1'}

# The host-memory budgets on a machine of 16 GB: throttle texture prefetch under commit pressure (worth an A/B test on the 1% lows)
.\scripts\play-amd.ps1 -Exe 'D:\Games\Example\game.exe' -Profile Performance -Build release -More @{VICTORY_RESIDENCY='1'}

# Both together
.\scripts\play-amd.ps1 -Exe 'D:\Games\Example\game.exe' -Profile Performance -Build release -More @{VICTORY_INDIRECT_WINDOW='1'; VICTORY_RESIDENCY='1'}
```

The `-FidelityFxDir` folder must contain the official AMD `amd_fidelityfx_upscaler_dx12.dll`. It is separate from the Microsoft `D3D12` folder. See the [Belobug notes](README.belobug.md) for the upscaler version and additional renderer switches.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Shader Model 6.5 or `D3D12_ERROR_INVALID_REDIST` | Run the SDK setup and inspect `victory.exe config`. Verify that the two DLLs are beside the executable in `D3D12\` and that the driver supports Shader Model 6.6. |
| Black faces, missing walls, or a GPU reset | Reproduce on Stable. Record the first affected scene, whether the issue persists on a second run, and the exact driver and build. |
| First run stutters | New shader translations and driver pipeline creation can interrupt rendering. Exit normally, then repeat the same scene with the same cache to measure the difference. |
| Performance barely changes after lowering image quality | Log frame time and VRAM on the same route. Lower resolution reduces pixel work. Shader compilation, uploads, and CPU submission can still limit frame rate. |
| Fsr4K fails before showing a frame | Verify the DX12 upscaler path. Use Stable to check that the basic renderer starts. |

## Cache, saves, and benchmark reports

The `config` command shows the resolved game, cache, and data paths. By default, generated cache data is under `%LOCALAPPDATA%\victory\cache` and local title data is under `%LOCALAPPDATA%\victory\data`. To compare builds with separate caches or saves, use explicit `VICTORY_CACHE_DIR` and `VICTORY_DATA_DIR` paths outside the clone.

Repeat the opening close-up and a fixed driving route. Record Windows build, commit, CPU, GPU, driver, RAM, profile, resolution, median and p95 frame times, peak VRAM, and visual faults. Record cold and warm results separately. Compare gameplay and cutscene measurements separately from menu FPS. See the [AMD testing guide](AMD-TESTING.md).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE), [upstream credits](README.belobug.md#credits), and the [asset policy](docs/asset-policy.md). Supply your own title files locally.
