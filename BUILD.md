# Building Better Portal 2 from Source

This repository includes:
- **[src/](src/)** — the complete C/C++/header/VPC/shader/Squirrel source tree for all 20 published DLLs and their static libraries (9,174 text source files, excluding compiled `.lib`/`.obj`/`.pdb` artifacts and unrelated SDK/console trees).
- **[patches/better_portal_2.patch](patches/better_portal_2.patch)** — the exact unified `git diff` of all 82 modified source files relative to upstream [`3kh0/portal-2`](https://github.com/3kh0/portal-2) (`cbd804e`).

---

## Toolchain & Prerequisites

- **OS**: Windows (x64 host targeting Win32 / x86)
- **Compiler**: Visual Studio 2026 Community (MSVC `v145`, Windows SDK `10.0.26100.0`)
- **Perl**: Required to convert Squirrel `.nut` scripts to `*_nut.h` headers during build (Git for Windows provides `C:\Program Files\Git\usr\bin\perl.exe`).
- **Upstream Prebuilt SDK Libraries**: Building directly from a full clone of `3kh0/portal-2` provides the upstream third-party/binary dependencies not mirrored in `src/` (such as `lib/public/tier0.lib`, `lib/public/vstdlib.lib`, `lib/public/steam_api.lib`, DirectX 9 SDK libs, `jpeglib.lib`, `libpng.lib`, `S3_intrf.obj`, `S3_quant.obj`, `responserules_runtime.lib`, `puzzlemaker_lib.lib`, and `devtools/bin/vpc.exe`).

---

## Reproducing the Build from Upstream + Patch

1. Clone `3kh0/portal-2` (`cbd804e`) and apply `patches/better_portal_2.patch`:
   ```powershell
   git clone https://github.com/3kh0/portal-2.git
   cd portal-2
   git apply path\to\Better_Portal_2\patches\better_portal_2.patch
   ```

2. Generate Win32 `.vcxproj` files with `devtools\bin\vpc.exe` (for `portal2` game + engine + VGUI targets).

3. **Native `v145` static third-party builds & MSVC `v145` project tweaks**:
   - **Rebuild `libspeex.lib` natively with `v145`** from the 29 C files in `engine\voice_codecs\speex\source\libspeex\` (`/O2 /MT /DWIN32 /DNDEBUG /D_LIB /DRELEASE /Dinline=__inline`) into `engine\voice_codecs\speex\source\win32\libspeex\Release\libspeex.lib` — eliminates VC2005 `_iob` / UCRT `_lock_file` crashes in `vaudio_speex.dll`.
   - **Rebuild `libprotobuf.lib` natively with `v145`** from `thirdparty\protobuf-2.3.0` into `lib\public\libprotobuf.lib`.
   - **Patch `_MSC_VER=1600` → `_MSC_VER=1900` linker directives** in the two source-less non-STL prebuilt static libraries (`lib\public\responserules_runtime.lib` and `lib\common\puzzlemaker_lib.lib`) so MSVC `v145` accepts them without `LNK2038`.
   - **Disable `/SAFESEH`** (`<ImageHasSafeExceptionHandlers>false</ImageHasSafeExceptionHandlers>`) in projects linking prebuilt non-SAFESEH objects (`client_portal2`, `materialsystem`, `engine`, `shaderapidx9`, `vaudio_speex`, `vguimatsurface`).
   - **Add `legacy_stdio_definitions.lib`** to `shaderapidx9.vcxproj` (for prebuilt `d3dx9` / legacy stdio symbols).
   - **Disable legacy CEF/HTML windows** in `vguimatsurface.vcxproj` (remove `ENABLE_CHROMEHTMLWINDOW`, `ENABLE_HTMLWINDOW`, `chromehtmlwindow.cpp`, `htmlwindow.cpp`, and `libcef*.lib`).

4. **Rebuild all Source static libraries (`Release | Win32`, `PlatformToolset=v145`)**:
   `appframework`, `bitmap`, `blobulator`, `bonesetup`, `bzip2`, `choreoobjects`, `dmxloader`, `gcsdk`, `interfaces`, `matchmakingbase`, `mathlib`, `matsys_controls`, `meshutils`, `particles`, `raytrace`, `shaderlib`, `tier1`, `tier2`, `tier3`, `vgui_controls`, `vgui_surfacelib`, `videocfg`, `vpklib`, `vtf`.

5. **Build all 20 runtime DLLs sequentially** (sequential builds avoid `LNK1318` PDB RPC collisions):
   ```powershell
   $env:PATH = "C:\Program Files\Git\usr\bin;" + $env:PATH
   $msbuild = "C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Current\Bin\MSBuild.exe"
   & $msbuild "<project>.vcxproj" `
     /p:Configuration=Release /p:Platform=Win32 /p:PlatformToolset=v145 `
     /p:WindowsTargetPlatformVersion=10.0.26100.0 `
     /p:PreBuildEventUseInBuild=false /p:PostBuildEventUseInBuild=false `
     /p:TreatWarningAsError=false /m /v:minimal /clp:ErrorsOnly
   ```

   **Targets built (20 DLLs)**:
   - `portal2/bin/`: `game/client/client_portal2.vcxproj`, `game/server/server_portal2.vcxproj`, `matchmaking/matchmaking_portal2.vcxproj`
   - `bin/`: `engine/engine.vcxproj`, `materialsystem/materialsystem.vcxproj`, `materialsystem/shaderapidx9/shaderapidx9.vcxproj`, `materialsystem/stdshaders/stdshader_dx9.vcxproj`, `studiorender/studiorender.vcxproj`, `datacache/datacache.vcxproj`, `filesystem/filesystem_stdio.vcxproj`, `vscript/vscript.vcxproj`, `soundemittersystem/soundemittersystem.vcxproj`, `soundsystem/soundsystem.vcxproj`, `engine/voice_codecs/speex/vaudio_speex.vcxproj`, `inputsystem/inputsystem.vcxproj`, `launcher/launcher.vcxproj`, `serverbrowser/serverbrowser.vcxproj`, `vgui2/src/vgui_dll.vcxproj`, `vguimatsurface/vguimatsurface.vcxproj`, `scenefilecache/scenefilecache.vcxproj`

---

## Key Steam ABI Bridges (in `patches/better_portal_2.patch`)

| File | Why It's Needed for Modern Steam Portal 2 |
|---|---|
| `public/tier0/threadtools.h` | Steam's `tier0.dll!AllocateThreadID` hands out up to `128` (`0x80`) thread IDs; 2011 headers sized `MAX_THREADS_SUPPORTED` to `32`, causing OOB crashes in `datacache`, `engine`, `client`, and `server` on modern multi-core CPUs. |
| `public/vphysics_interface.h` | Steam's `vphysics.dll` uses a 156-byte (`0x9C`) `surfacedata_t` (vs 128 bytes in 2011); mismatched offsets caused `maxSpeedFactor` to read `0.0` (blocking all WASD movement). |
| `public/icvar.h` | Steam's `vstdlib.dll` added `virtual ~ICVarIteratorInternal() {}` at vtable slot 0 (5 slots total); missing it caused `_purecall` (`R6025`) when saving `config.cfg`. |
| `public/dt_recv.cpp` | Steam's post-2021 datatable collapsible check tests bit 20 (`1 << 20`) on static baseclass `RecvPropDataTable` flags. |
| `game/client/in_main.cpp` | Modern Steam enforces `FCVAR_CLIENTCMD_CAN_EXECUTE` on input `ConCommand`s (`+forward`, `+jump`, etc.). |
| `tier1/keyvalues.cpp` | UCRT `strtod()` parses C99 `0x` hex floats, corrupting `"0x10de"` vendor/device IDs in `moddefaults.txt` / `dxsupport.cfg` unless guarded like POSIX. |
