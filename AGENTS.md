# AGENTS.md — Better Portal 2 Engineering Guide

Instructions for AI coding agents working on **Better Portal 2** (cohesive 20-DLL Windows x86 rebuild of Portal 2 for modern Steam installs).

---

## 1. Repository Layout

- `bin/` (17 DLLs) + `portal2/bin/` (3 DLLs) — published Windows x86 Release DLLs (all 20 must stay ABI-coherent and be deployed together).
- `src/` — full C/C++/header/VPC/shader/Squirrel source tree for all 20 DLLs and their static libraries (9,174 text source files; zero build artifacts).
- `patches/better_portal_2.patch` — exact unified diff of all modified source files against upstream `3kh0/portal-2` (`cbd804e`). Keep this in sync whenever `src/` changes.
- `SHA256SUMS.txt` — lowercase SHA-256 hashes of all 20 published DLLs (verified by `install.ps1`).
- `install.ps1` / `restore.ps1` — PowerShell 5.1+ scripts for safe installation (with non-destructive `_backup_orig` backups) and rollback.
- `BUILD.md` / `CHANGELOG.md` / `SKILL.md` — build recipe, change history, and reusable agent workflow skill.

---

## 2. Non-Negotiable Rules

### Cohesive Stack Rule
- **Never mix** our 2011-base rendering/engine/VGUI DLLs (`engine.dll`, `materialsystem.dll`, `shaderapidx9.dll`, `stdshader_dx9.dll`, `studiorender.dll`, `datacache.dll`, `vgui2.dll`, `vguimatsurface.dll`, `serverbrowser.dll`) with Steam's 2021+ copies of those same DLLs — doing so causes immediate startup crashes or resolution corruption due to mismatched `MaterialSystem_Config_t` / `ISurface` / `QueuedLoader` structs.
- Only these Steam originals remain untouched alongside our 20 DLLs: `portal2.exe`, `tier0.dll`, `vstdlib.dll`, `steam_api.dll`, `steamclient.dll`, `vphysics.dll`, `localize.dll`, `valve_avi.dll`, `vaudio_miles.dll`, `binkw32.dll`, `mss32.dll`.

### Steam 2021+ ABI Invariants (NEVER REVERT)
Every one of these bridges was reverse-engineered from live Steam binaries and verified in-game. Do not remove or regress them:
1. **`src/public/tier0/threadtools.h`**: `#define MAX_THREADS_SUPPORTED 128` (matches Steam `tier0.dll!AllocateThreadID` `cmp esi, 0x80`). Reverting to `32` causes out-of-bounds crashes in `datacache`, `engine/spatialpartition.cpp`, and `collisionproperty.cpp` on modern multi-core CPUs.
2. **`src/public/vphysics_interface.h`**: `sizeof(surfacedata_t) == 156` (`0x9C`) — includes `high/mid/lowPitchOcclusion` in `surfaceaudioparams_t` (+12 B so `maxSpeedFactor` is at `+0x50` and `jumpFactor` at `+0x54`) and penetration/damage fields in `surfacegameprops_t` (+16 B). Reverting to 128 bytes breaks WASD/jump movement (`maxspd == 0`).
3. **`src/public/icvar.h`**: `ICVarIteratorInternal` **must** declare `virtual ~ICVarIteratorInternal() {}` at vtable slot 0 (5 slots total) to match Steam's `vstdlib.dll`. Removing it triggers `_purecall` (`R6025`) in `Host_WriteConfiguration` (`config.cfg` save).
4. **`src/public/dt_recv.cpp`**: `RecvPropDataTable` sets `SPROP_COLLAPSIBLE | (1 << 20)` on static baseclass datatables.
5. **`src/game/client/in_main.cpp`**: Input `ConCommand`s (`+forward`, `-forward`, `+jump`, etc.) carry `FCVAR_CLIENTCMD_CAN_EXECUTE`.
6. **`src/tier1/keyvalues.cpp`**: Guard `strtod()` against C99 `0x` hex-float literals unconditionally (not just `#ifdef POSIX`) so `"0x10de"` / `"0xffff"` in `moddefaults.txt` and `dxsupport.cfg` remain `TYPE_STRING` under Windows UCRT.
7. **`libspeex.lib` (`vaudio_speex.dll`)**: Must be compiled natively with `v145` from the 29 C files in `engine/voice_codecs/speex/source/libspeex/` — never link prebuilt VC2005 `libspeex.lib` (causes UCRT `_lock_file` crash on `fprintf(stderr, ...)`).

### Safety & Honesty Rules
- **Backup safety**: Never overwrite existing files inside `<Portal 2>\bin\_backup_orig\` or `<Portal 2>\portal2\bin\_backup_orig\`.
- **No stubs / no fake claims**: Always write complete implementations. Never claim a DLL or chapter is runtime-verified unless it was actually launched and tested in Portal 2.
- **Keep `SHA256SUMS.txt` and `patches/better_portal_2.patch` exact**: Every time a DLL is rebuilt and committed, regenerate `SHA256SUMS.txt` and refresh `patches/better_portal_2.patch` from the build repo's `git diff -- . ':!*.lib'`.

---

## 3. Building (Windows MSVC `v145`, Win32)

Full steps are in [BUILD.md](BUILD.md). Key build pitfalls to avoid:
- **Perl in `PATH`**: Prepend `C:\Program Files\Git\usr\bin` to `PATH` before invoking MSBuild so `.nut` → `*_nut.h` custom build steps succeed (if a `*_nut.h` becomes 0 bytes, delete it and rebuild with Perl in `PATH`).
- **Build DLL `.vcxproj` projects sequentially**: Running two large MSBuild invocations in parallel causes `LNK1318: Unexpected PDB error; RPC (23)`.
- **MSBuild command pattern** (Windows PowerShell 5.1):
  ```powershell
  $env:PATH = "C:\Program Files\Git\usr\bin;" + $env:PATH
  $msbuild = "C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Current\Bin\MSBuild.exe"
  & $msbuild "<project.vcxproj>" /p:Configuration=Release /p:Platform=Win32 /p:PlatformToolset=v145 /p:WindowsTargetPlatformVersion=10.0.26100.0 /p:PreBuildEventUseInBuild=false /p:PostBuildEventUseInBuild=false /p:TreatWarningAsError=false /m /v:minimal /clp:ErrorsOnly
  ```
- **When editing a static library** (`tier1`, `videocfg`, `particles`, `bonesetup`, `mathlib`, `vgui_controls`, `vgui_surfacelib`) or a **shared ABI header** (`public/tier0/threadtools.h`, `public/vphysics_interface.h`, `public/icvar.h`), rebuild the static lib first and then relink **every** affected DLL in the 20-DLL set.

---

## 4. Debugging Live Crashes

1. Ask the user to run Portal 2 with `-condebug -console` in Steam Launch Options (`portal2\console.log`).
2. Check for dumps in:
   - `<Portal 2>\portal2_assert_*.mdmp`
   - `%LOCALAPPDATA%\CrashDumps\portal2.exe.*.dmp`
   - `C:\Program Files (x86)\Steam\dumps\*portal2*.dmp`
   - Windows Application Event Log (Event ID `1000` for `portal2.exe`).
3. Parse the minidump with Python + `dbghelp.dll` (`SymInitialize` pointed at all local `Release*\*.pdb` directories, `SymLoadModuleEx`, `SymFromAddr`, `SymGetLineFromAddr64`) to resolve exact `module!Function+offset [file.cpp:line]`.
4. If the crash is in a Steam DLL (`tier0.dll`, `vstdlib.dll`, `vphysics.dll`, `localize.dll`, `valve_avi.dll`), inspect the caller's disassembly and Steam's vtable/struct layout via `dumpbin /disasm` and `dumpbin /exports` before changing any header.

---

## 5. Verification Checklist Before Publishing a Release

- [ ] All rebuilt DLLs pass `dumpbin /imports` against Steam's `tier0.dll`, `vstdlib.dll`, and `steam_api.dll` with zero missing symbols and no stray CRT/CEF DLLs (`libcef.dll`, `msvcr100.dll`, etc.).
- [ ] All 20 published DLLs in `bin/` and `portal2/bin/` match `SHA256SUMS.txt` byte-for-byte.
- [ ] `src/` and `patches/better_portal_2.patch` reflect the exact source used to compile the published DLLs.
- [ ] `install.ps1` and `restore.ps1` pass PowerShell AST parse verification.
- [ ] `CHANGELOG.md` and `README.md` accurately state what was live-tested vs compile/audit-only.
