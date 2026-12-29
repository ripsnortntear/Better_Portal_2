# Better Portal 2

An optimized, bug-fixed, modern-MSVC (`v145`) rebuild of **20 core Portal 2 Windows (x86) runtime DLLs** — spanning game logic, engine, DX9 rendering, shaders, audio, VScript, and VGUI — engineered as a drop-in cohesive stack for Steam Portal 2 installs.

> **Important:** Requires a legitimate Steam installation of **Portal 2** on Windows. Intended for single-player Story Mode / local play — do not join VAC-secured multiplayer servers with modified binaries.

---

## Highlights

- **Cohesive 20-DLL Engine + Game Stack**: Built together with MSVC `v145` (Release, Win32) so engine, materialsystem, DX9 shader API, studiorender, datacache, VGUI, and game modules share a consistent internal ABI.
- **Hot-Path Optimizations**:
  - Eliminated per-draw-call vertex-format validation overhead in PC Release builds (`shaderapidx9`).
  - Added O(1) texture-handle free-list and pixel-shader fog parameter caching (`shaderapidx9`).
  - Replaced O(N²) audio channel sorting/scanning with O(N log N) sorting (`engine` audio mixer).
  - Pooled Squirrel `Vector` and `HSQOBJECT` allocations (`vscript`).
  - Cached static-prop material proxy flags (`engine`), pose-parameter indices, material references, and `ClientClass*` lookups (eliminating per-frame `dynamic_cast` calls in personality cores and `SetupBones`).
  - Gated paint-stream `UpdateRefractTexture()` to once per `(frame, view, splitscreen slot)`, removed redundant fallback portal render targets on hardware with stencil buffers, and switched full-screen stencil clears to hardware `ClearBuffers`.
  - Replaced `std::make_heap` + `std::sort_heap` with `std::sort` across particle sorters, and replaced `Length()` with `LengthSqr()` on hot gameplay/movement paths.
- **Bug, Crash, NaN & Memory Leak Fixes**:
  - Fixed out-of-bounds read in the audio mixer channel loop (`snd_mix.cpp`).
  - Fixed vertex/index buffer overflow tracking in particle batching (`particles.cpp`) and guarded divide-by-zero NaN paths in particle render ops and bone IK/constraints.
  - Fixed clipped studio decal normal interpolation (`r_studiodecal.cpp`), paint blob splitscreen scaling and tractor-beam ray extents, `CPortalLaser::InPVS()` portal visibility, and multiple null-pointer dereferences and memory leaks (`sfm_ambientocclusion.cpp`, `snd_wave_mixer.cpp`, `snd_wave_source.cpp`, `mm_dlc.cpp`, `sys_session.cpp`, `basefilesystem.cpp`, `trigger_tractorbeam.cpp`).
- **Modern Steam & Hardware Compatibility Bridges**:
  - Updated `MAX_THREADS_SUPPORTED` from `32` to `128` to match Steam's modern `tier0.dll` on high-core-count CPUs (prevents out-of-bounds crashes in `datacache`, `engine`, `client`, and `server`).
  - Updated `surfacedata_t` (128 → 156 bytes) to match Steam's `vphysics.dll` byte-for-byte.
  - Matched Steam's `vstdlib.dll` 5-slot `ICVarIteratorInternal` vtable (`virtual ~ICVarIteratorInternal()`), `RecvPropDataTable` collapsible flag (`1 << 20`), and `FCVAR_CLIENTCMD_CAN_EXECUTE` on input commands.
  - Fixed UCRT `strtod("0x...")` C99 hex-float parsing in `KeyValues` so GPU vendor/device IDs in `moddefaults.txt` and `dxsupport.cfg` stay strings, plus unsigned VRAM handling for 8 GB+ GPUs.
  - Rebuilt `libspeex` natively with `v145` from source so `vaudio_speex.dll` uses native UCRT `stderr`.

See [CHANGELOG.md](CHANGELOG.md) for the complete module-by-module list of changes.

---

## Source Code & Auditability

Every DLL published in this repository was built from the source code included right here so anyone can inspect what is inside:

- **[src/](src/)** — complete C/C++/header/VPC/shader/Squirrel source files for all 20 DLLs and their static libraries (9,174 source files, zero build artifacts).
- **[patches/better_portal_2.patch](patches/better_portal_2.patch)** — exact unified `git diff` of all **82 modified source files** (`+798 / -474` lines) on top of upstream [`3kh0/portal-2`](https://github.com/3kh0/portal-2) (`cbd804e`).
- **[BUILD.md](BUILD.md)** — full MSVC `v145` build instructions and notes on every modern Steam ABI bridge.
- **[AGENTS.md](AGENTS.md)** & **[SKILL.md](SKILL.md)** — AI agent instructions and operational runbook covering build pitfalls, Steam ABI invariants, minidump PDB debugging, and release verification.

---

## Included Modules (20 DLLs)

All 20 DLLs must be installed **together** as a cohesive set (do not mix individual rendering/VGUI DLLs with Steam's originals):

| Location | Modules |
|---|---|
| `portal2/bin/` (3) | `client.dll`, `server.dll`, `matchmaking.dll` |
| `bin/` (17) | `engine.dll`, `materialsystem.dll`, `shaderapidx9.dll`, `stdshader_dx9.dll`, `studiorender.dll`, `datacache.dll`, `filesystem_stdio.dll`, `vscript.dll`, `soundemittersystem.dll`, `soundsystem.dll`, `vaudio_speex.dll`, `inputsystem.dll`, `launcher.dll`, `serverbrowser.dll`, `vgui2.dll`, `vguimatsurface.dll`, `scenefilecache.dll` |

**Kept from your Steam install (untouched):** `portal2.exe`, `tier0.dll`, `vstdlib.dll`, `steam_api.dll`, `steamclient.dll`, `vphysics.dll`, `localize.dll`, `valve_avi.dll`, `vaudio_miles.dll`, `binkw32.dll`, `mss32.dll`.

---

## Installation

### Option 1: Automated PowerShell Installer (Recommended)

1. Download and extract the latest release archive from **Releases** (or clone this repository).
2. Open PowerShell in the extracted folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

If Portal 2 is installed in a non-default Steam library, pass `-Portal2Path`:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Portal2Path "D:\SteamLibrary\steamapps\common\Portal 2"
```

What `install.ps1` does:
- Safely backs up all 20 original Steam DLLs into `bin\_backup_orig\` and `portal2\bin\_backup_orig\` (existing backups are **never** overwritten).
- Copies all 20 DLLs and verifies every file's SHA-256 checksum against [SHA256SUMS.txt](SHA256SUMS.txt).

### Option 2: Manual Installation

1. Back up the 17 replaced DLLs in `<Portal 2>\bin\` and the 3 replaced DLLs in `<Portal 2>\portal2\bin\`.
2. Copy the `bin\` and `portal2\` folders from this release into your `<Portal 2>\` directory, overwriting when prompted.

### Uninstalling / Restoring Vanilla Steam

Run the included restore script:

```powershell
powershell -ExecutionPolicy Bypass -File .\restore.ps1
```

You can also use Steam's **Properties → Installed Files → Verify integrity of game files** at any time to return to a 100% stock install.

---

## Verification Status & Known Limitations

- **Verified live on Windows (2560×1440 borderless, Steam Portal 2):**
  - Startup, main menu, Video Options apply (saving `video.txt` and `config.cfg`).
  - Story Mode Chapters 1 (`sp_a1_intro1` through `sp_a1_intro5`): mouse look, WASD + jump movement, portal gun pickup, portals, Bink arrival videos, level transitions, autosave / manual save, and clean shutdown.
- **Not yet live-tested:**
  - Later campaign chapters (gels/paint, thermal discouragement beams, excursion funnels, hard light bridges, Wheatley / finale chambers) — code changes in those subsystems are compile-, link-, and static-audit-verified, not yet playtested end-to-end.
  - Co-op, online matchmaking, and Community Test Chambers / Workshop.
- **Intentional limitations:**
  - **Windows x86 only** (no Linux/macOS builds).
  - **Embedded CEF/HTML windows disabled** in `vguimatsurface.dll` (removes legacy `libcef.dll` dependency; in-game web browser views / MOTD HTML pages are unavailable).
  - **Single-player / offline use**: do not use modified DLLs on VAC-secured servers.

---

## Credits & Legal

- Portal 2 and the Source Engine are © Valve Corporation. This repository distributes community-patched DLLs, their corresponding source files (`src/`), the unified patch (`patches/better_portal_2.patch`), and install scripts; you must own Portal 2 on Steam.
