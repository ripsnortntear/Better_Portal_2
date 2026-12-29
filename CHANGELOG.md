# Changelog

## v1.0.0 — Initial Cohesive 20-DLL Release

### Portal 2 Gameplay (`client.dll`, `server.dll`, `matchmaking.dll`)
- **Paint / Gel rendering & physics**:
  - Fixed splitscreen scale bug in `c_paintblob_render.cpp` (`flViewScale *= 1.26f` instead of overwriting `flViewScale = 1.26f`).
  - Fixed tractor-beam ray extents in `paint_blobs_shared.cpp` (`(r, r, r)` instead of `(0, r, r)`), reused scratch vectors in `PaintBlobUpdate`, and skipped `invBlobRay` setup when no candidate entities are enumerated.
  - Cached `CMaterialReference` in `c_paint_stream` and `c_prop_paint_bomb`, gated `UpdateRefractTexture()` to once per `(framecount, CurrentViewID, active splitscreen slot)`, early-outed `DrawBlobs` before `BuildPortalMatrixListInAABB`, replaced `pow(x, 2)` with `x * x`, hoisted `ghostTransformMatrices`, and removed an unchecked `pPlayer->EyePosition()` dereference in `c_prop_paint_bomb.cpp`.
  - Added bounds check in `paint_power_user.h` (`ForcePaintPowerToState`).
- **Portals, Lasers, Tractor Beams & Entities**:
  - Gated fallback `m_Portal1Texture` / `m_Portal2Texture` allocation on `StencilBufferBits() == 0` (`portal_render_targets.cpp`) and replaced `PerformFullScreenStencilOperation()` with hardware `ClearBuffers(false, false, true)` (`portalrender.cpp`).
  - Implemented portal-aware `CPortalLaser::InPVS()` and preserved `SetNextThink` scheduling when out of PVS (`env_portal_laser.cpp`).
  - Added null check before `ForceDetachEntity` in `trigger_tractorbeam.cpp`.
  - Deferred `ClipRayToEntity` surface lookup for carved entities until after both entity trace loops and cached `portal_trace_shrink_ray_each_query` (`portal_util_shared.cpp`).
  - Removed duplicate `m_bRusted` branches for reflective cube skins (`prop_weightedcube.cpp`).
  - Replaced per-bind `dynamic_cast` calls in `CLightedMouthProxy::OnBind` (`c_npc_personality_core.cpp`) with cached `ClientClass*` checks, and replaced `dynamic_cast<CBaseAnimating*>` in `CPortal_Player::SetupBones` with `GetMoveParent()->GetBaseAnimating()`.
  - Cached pose parameter indices in `c_prop_tractorbeam.cpp` and `npc_security_camera.cpp`.
  - Added null checks for `g_pCVar->FindVar("sv_maxreplay")` in `portal_gamerules.cpp` and `portal_mp_gamerules.cpp`.
  - Replaced `Length()` with `LengthSqr()` across hot movement/animation/grab/NPC checks (`portal_player_shared.cpp`, `portal_gamemovement.cpp`, `portal_playeranimstate.cpp`, `portal_grabcontroller_shared.cpp`, `prop_personality_sphere.cpp`, `npc_hover_turret.cpp`).
- **Matchmaking**:
  - Fixed two null-pointer dereferences occurring before null checks in `mm_dlc.cpp` and `sys_session.cpp`.

### Rendering, Shaders, Particles & Bone Setup (`materialsystem.dll`, `shaderapidx9.dll`, `stdshader_dx9.dll`, `studiorender.dll`)
- **DX9 Shader API (`shaderapidx9.dll`)**:
  - Disabled per-draw-call `IsValidVertexFormat_Internal()` validation in PC Release builds (`meshdx8.cpp`).
  - Added O(1) `m_FreeTextureHandles` free-list and 4-float `m_CachedPixelFogParams` cache in `SetPixelShaderFogParams` (`shaderapidx8.cpp`).
  - Fixed unsigned VRAM sizing in `shaderdevicebase.cpp` so 8 GB+ GPUs do not wrap 32-bit signed `int` negative during video auto-configuration.
- **Material System & Shaders (`materialsystem.dll`, `stdshader_dx9.dll`)**:
  - Collapsed per-draw-batch debug overrides behind a single fast-path branch (`shadersystem.cpp`).
  - Added null check on `GetTextureValue()` in `CompareMaterialCombos` (`cmatrendercontext.cpp`).
  - Fixed `pvDirections` array memory leak in `sfm_ambientocclusion.cpp`.
- **StudioRender (`studiorender.dll`)**:
  - Fixed clipped studio decal normal interpolation (`r_studiodecal.cpp`, using `m_Normal` instead of `m_Position`).
  - Replaced `Length()` with `LengthSqr() < 0.01f` in `studiorendercontext.cpp`.
- **Particles & BoneSetup (linked into `client.dll` / `server.dll`)**:
  - Fixed vertex/index buffer overflow tracking in `BuildBatchList` and preserved `m_flPrevLastUpdateTime` before updating `m_flLastUpdateTime` in `UpdateHitBoxInfo` (`particles.cpp`).
  - Guarded two `1.0f / flMag` divide-by-zero NaN bugs in `builtin_particle_render_ops.cpp`.
  - Replaced all 5 `make_heap` + `sort_heap` calls in `particle_sort.cpp` with `std::sort`.
  - Clamped dot products and guarded collinear cross products against NaN quaternions (`bone_setup.cpp`, `bone_constraint.cpp`) and eliminated 3 redundant `sqrtf` calls (`bone_ik.cpp`).

### Engine, Audio, VScript & FileSystem (`engine.dll`, `datacache.dll`, `filesystem_stdio.dll`, `vscript.dll`, `soundsystem.dll`, `vaudio_speex.dll`, `vgui2.dll`, `vguimatsurface.dll`)
- **Engine & Audio**:
  - Fixed out-of-bounds read ordering (`m_channelInfo[j]` checked before `j < MAX_CHANNELS`) and replaced O(N²) + full-128 `qsort` with O(N log N) `m_numChans` sort + O(N) scan in `engine/audio/private/snd_mix.cpp`.
  - Cached `ModelHasMaterialProxy(m_pModel)` in `StaticPropMgr.cpp`.
  - Fixed `hUDP` initialization in `net_ws.cpp`, early-out unchanged string tables in `networkstringtable.cpp`, and cleaned up hot-path checks in `gl_rsurf.cpp` and `r_areaportal.cpp`.
  - Fixed memory leaks on unsupported formats / reallocations in `soundsystem` (`snd_wave_mixer.cpp`, `snd_wave_source.cpp`).
  - Rebuilt `libspeex.lib` natively from all 29 C sources with MSVC `v145` so `vaudio_speex.dll` uses native UCRT `stderr` instead of VC2005 `_iob`.
- **VScript (`vscript.dll`)**:
  - Fixed `delete[] pBuf` mismatch and pooled Squirrel-owned `Vector` and `HSQOBJECT` allocations via `CUtlMemoryPool` (`vsquirrel.cpp`), with `TranslateCall` properly returning pooled `FIELD_HSCRIPT` parameters to the pool.
- **FileSystem (`filesystem_stdio.dll`)**:
  - Guarded `ctime()` NULL return and `pString[-1]` out-of-bounds write in `FileTimeToString` (`basefilesystem.cpp`).
- **VGUI (`vgui2.dll`, `vguimatsurface.dll`)**:
  - Built cohesively against our engine/materialsystem headers with legacy CEF/HTML windows disabled (eliminating `libcef.dll` coupling).

### Modern Steam & Toolchain (`v145` / UCRT) Compatibility Fixes
- **`public/tier0/threadtools.h`**: Raised `MAX_THREADS_SUPPORTED` from `32` to `128` to match Steam's `tier0.dll!AllocateThreadID` (`0x80`), preventing out-of-bounds crashes on modern multi-core CPUs in `datacache`, `engine`, `client`, and `server`.
- **`public/vphysics_interface.h`**: Updated `surfacedata_t` from 128 bytes to 156 bytes (`0x9C`) to match Steam's `vphysics.dll` byte-for-byte.
- **`public/icvar.h`**: Added `virtual ~ICVarIteratorInternal() {}` at slot 0 to match Steam's 5-slot `vstdlib.dll` `CCVarIteratorInternal` vtable.
- **`public/dt_recv.cpp`**: Set `SPROP_COLLAPSIBLE | (1 << 20)` on static baseclass `RecvPropDataTable` entries for Steam compatibility.
- **`game/client/in_main.cpp`**: Added `FCVAR_CLIENTCMD_CAN_EXECUTE` to input `ConCommand`s (`+forward`, `+jump`, etc.).
- **`tier1/keyvalues.cpp` & `videocfg/videocfg.cpp`**: Guarded `KeyValues` against UCRT's C99 `0x` hex-float parsing in `strtod()` so hex GPU IDs in `moddefaults.txt` and `dxsupport.cfg` stay `TYPE_STRING`; added vendor ID check for specific device ranges and desktop resolution fallback when `setting.defaultres` is missing.
- **Math/Float precision**: Fixed `abs(float)` truncation bugs to `fabsf()` in `lerp_functions.h`, `userfunctions.cpp`, `bitbuf.cpp`, and `newbitbuf.cpp`.
