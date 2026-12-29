---
name: better-portal-2
description: Use when building, patching, debugging crashes, verifying ABI compatibility, or publishing DLL releases for Better Portal 2 (20-DLL Windows x86 MSVC v145 Source Engine stack on Steam Portal 2).
metadata:
  category: technique
  triggers: Better Portal 2, portal-2, Source Engine DLL, v145, shaderapidx9, vguimatsurface, Portal 2 crash dump, surfacedata_t, MAX_THREADS_SUPPORTED
---

# Better Portal 2 Workflow

Step-by-step operational runbook for developing, debugging, verifying, and releasing Better Portal 2's cohesive 20-DLL Windows x86 stack.

## When to Use

- Modifying or optimizing Portal 2 client, server, engine, materialsystem, shaderapidx9, VGUI, or VScript source code.
- Rebuilding any of the 20 Windows x86 DLLs with MSVC `v145`.
- Diagnosing a live crash, resolution bug, missing UI, or input/movement failure on Steam Portal 2.
- Packaging or updating `Better_Portal_2` releases (`SHA256SUMS.txt`, `src/`, `patches/better_portal_2.patch`, GitHub Release).

## Core Architecture Rules

1. **Always deploy all 20 DLLs together**:
   - `portal2/bin/` (3): `client.dll`, `server.dll`, `matchmaking.dll`
   - `bin/` (17): `engine.dll`, `materialsystem.dll`, `shaderapidx9.dll`, `stdshader_dx9.dll`, `studiorender.dll`, `datacache.dll`, `filesystem_stdio.dll`, `vscript.dll`, `soundemittersystem.dll`, `soundsystem.dll`, `vaudio_speex.dll`, `inputsystem.dll`, `launcher.dll`, `serverbrowser.dll`, `vgui2.dll`, `vguimatsurface.dll`, `scenefilecache.dll`
   - Keep Steam originals for: `portal2.exe`, `tier0.dll`, `vstdlib.dll`, `steam_api.dll`, `steamclient.dll`, `vphysics.dll`, `localize.dll`, `valve_avi.dll`, `vaudio_miles.dll`, `binkw32.dll`, `mss32.dll`.
2. **Never regress the 7 Steam 2021+ / UCRT ABI bridges** (see [AGENTS.md](AGENTS.md#steam-2021-abi-invariants-never-revert)):
   - `MAX_THREADS_SUPPORTED 128` (`public/tier0/threadtools.h`)
   - 156-byte `surfacedata_t` (`public/vphysics_interface.h`)
   - 5-slot `ICVarIteratorInternal` with `virtual ~ICVarIteratorInternal() {}` (`public/icvar.h`)
   - `SPROP_COLLAPSIBLE | (1 << 20)` in `RecvPropDataTable` (`public/dt_recv.cpp`)
   - `FCVAR_CLIENTCMD_CAN_EXECUTE` on input `ConCommand`s (`game/client/in_main.cpp`)
   - Unconditional `0x` hex-float guard on `strtod()` in `KeyValues` (`tier1/keyvalues.cpp`)
   - Native `v145` build of `libspeex.lib` for `vaudio_speex.dll`

## Workflow 1: Build & Verify DLLs

1. Ensure Git's `perl.exe` is on `PATH` and build projects **sequentially** (never parallel MSBuild across `.vcxproj` files — avoids `LNK1318`):
   ```powershell
   $env:PATH = "C:\Program Files\Git\usr\bin;" + $env:PATH
   $msbuild = "C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Current\Bin\MSBuild.exe"
   & $msbuild "<proj.vcxproj>" `
     /p:Configuration=Release /p:Platform=Win32 /p:PlatformToolset=v145 `
     /p:WindowsTargetPlatformVersion=10.0.26100.0 `
     /p:PreBuildEventUseInBuild=false /p:PostBuildEventUseInBuild=false `
     /p:TreatWarningAsError=false /m /v:minimal /clp:ErrorsOnly
   ```
2. If you touched a static library (`tier1`, `videocfg`, `particles`, `bonesetup`, `mathlib`, `vgui_controls`, `vgui_surfacelib`) or a public ABI header (`threadtools.h`, `vphysics_interface.h`, `icvar.h`), rebuild the static lib first and relink every dependent DLL.
3. Verify zero unresolved imports against Steam's `tier0.dll`, `vstdlib.dll`, and `steam_api.dll` using `dumpbin /imports` and `dumpbin /exports`.

## Workflow 2: Debug a Live Steam Crash

1. Collect evidence from:
   - `<Portal 2>\portal2\console.log` (requires `-condebug -console` launch options)
   - `<Portal 2>\portal2_assert_*.mdmp` or `%LOCALAPPDATA%\CrashDumps\portal2.exe.*.dmp`
   - Windows Event Log (`Get-WinEvent -FilterHashtable @{LogName='Application'; Id=1000}`)
2. Resolve the minidump stack trace against local `Release*\*.pdb` files using Python + `dbghelp.dll` (`SymInitialize`, `SymLoadModuleEx`, `SymFromAddr`, `SymGetLineFromAddr64`).
3. Match symptom patterns fast:
   - `_lock_file` / `fprintf` inside a prebuilt `.lib`: VC2005/2010 `_iob` mismatch against UCRT — rebuild that library from source with `v145`.
   - `_purecall` (`R6025`) inside a Steam DLL: vtable slot shift (usually an added `virtual ~Destructor()` at slot 0) — verify with `dumpbin /disasm` and RTTI COL scan.
   - Access violation indexing `[g_nThreadID]`: array sized below `MAX_THREADS_SUPPORTED` (`128`).
   - 640×480 / broken video defaults: check `update\cfg\video.txt` and `videodefaults.txt`, and confirm `KeyValues` keeps `"0x..."` hex strings as `TYPE_STRING`.

## Workflow 3: Deploy & Publish Release

1. **Test install locally** without ever overwriting existing `_backup_orig` originals:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```
2. **Sync `Better_Portal_2` repo** after live playtesting:
   - Copy all 20 verified DLLs into `bin/` and `portal2/bin/`.
   - Regenerate `SHA256SUMS.txt` (lowercase hex, two spaces, forward-slash relative paths).
   - Sync modified source files into `src/` and regenerate `patches/better_portal_2.patch` (`git diff -- . ':!*.lib'`).
   - Update `CHANGELOG.md` and `README.md` with exact, honest verification scope.
3. **Publish GitHub Release**:
   - Zip `bin/`, `portal2/`, `install.ps1`, `restore.ps1`, `README.md`, `CHANGELOG.md`, `SHA256SUMS.txt`.
   - Use single-quoted PowerShell here-strings (`@' ... '@`) when piping release notes to `gh release create --notes-file -`.

## Common Pitfalls

| Pitfall | Fix |
|---|---|
| `LNK1318: Unexpected PDB error` | Run MSBuild sequentially across `.vcxproj` targets. |
| 0-byte `*_nut.h` compile errors | Prepend `C:\Program Files\Git\usr\bin` to `PATH`, delete 0-byte `*_nut.h`, rebuild. |
| Mixing our `materialsystem`/`engine` with Steam's `vguimatsurface` | Always install all 20 DLLs together. |
| `Get-FileHash` missing in restricted PS 5.1 shells | Use `[System.Security.Cryptography.SHA256]::Create()` directly. |
| Overwriting user's stock backups | Always check `if (-not (Test-Path $bak))` before copying to `_backup_orig`. |
