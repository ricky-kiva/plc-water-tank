# Implementation Plan: Phase 1 — Simulation Setup & Modbus I/O Foundation

**Source Specs:** [requirements.md](requirements.md) · [specs/roadmap.md](../roadmap.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#1` · Branch `feature/1-simulation-modbus-foundation`

## Overview

Build the simulation scene and CODESYS Modbus TCP I/O foundation in two sequential task groups so Phase 2 control logic can bind directly to verified `GVL_IO` / `GVL_Process` variables and IEEE 754 float helpers.

---

## Task Group 1: FactoryForge Scene & Sidecar Verification

### Task 1: Set up FactoryForge scene and verify Modbus sidecar map
**Description:** Create the FactoryForge 3D scene with `LevelTank` (`tank`, engineering mode `0.0–100.0 %`) and `AlarmBeacon` (`beacon`), save it in `simulation/` at project root, launch `factoryforge-sidecar connect --driver modbus-tcp -o port 5502`, and verify the startup address map.

**Acceptance Criteria:**
- [x] FactoryForge scene is saved in `simulation/` and contains `tank` (`LevelTank`, engineering mode) and `beacon` (`AlarmBeacon`).
- [x] `factoryforge-sidecar` binds cleanly on `127.0.0.1:5502`.
- [x] Printed tag-to-Modbus map matches [requirements.md](requirements.md) Section 3.

**Verification:**
- [x] Manual check: inspect sidecar stdout address table after opening the scene and starting the sidecar.

**Dependencies:** None  
**Files / Artifacts:** `simulation/tank_level_monitoring.json`  
**Estimated Scope:** Small (1 scene + CLI verification)

---

## Task Group 2: CODESYS `ModbusFB` Client/Server, Data Types & Float Helpers

### Task 2: Configure CODESYS `ModbusFB` client/server, `DUTs`, and `GVLs`
**Description:** Add `ModbusFB` (`4.5.0.0`), create `E_MachineState`, `GVL_IO` (all FactoryForge and SCADA contract buffers + `stScadaDataModel`), `GVL_Process`, `FB_ScadaModbusServer` (`127.0.0.1:502`), and `FB_SimModbusClient` (`127.0.0.1:5502` sequential request cycle) in `plc-water-tank.project`.

**Acceptance Criteria:**
- [x] `FB_SimModbusClient` (`127.0.0.1:5502`) and `FB_ScadaModbusServer` (`127.0.0.1:502`, `GVL_IO.stScadaDataModel` non-overlapping `0x`/`1x`/`3x`/`4x` tables) compile cleanly.
- [x] All FactoryForge buffers (`beacon.*`, `tank.*`) and SCADA contract buffers (`1x0–1x3`, `3x0–3x10`, `0x0`, `4x0–4x5`) are defined in `GVL_IO`.
- [x] `E_MachineState` (`STOPPED := 0`, `RUNNING := 1`, `FAULT := 2`) and `GVL_Process` are created cleanly.

**Verification:**
- [x] Build succeeds: `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors and `0` warnings.
- [x] Data model check: `codesys_sim_test` confirms `FB_ScadaModbusServer` starts (`xRunning = TRUE`, `xError = FALSE`) with `GVL_IO.stScadaDataModel`.

**Dependencies:** Task 1  
**Files / Objects:** `plc-water-tank.project`, `plc-water-tank_src/` (`ModbusFB`, `E_MachineState`, `GVL_IO`, `GVL_Process`, `FB_ScadaModbusServer`, `FB_SimModbusClient`)  
**Estimated Scope:** Medium (library + 5 ST objects)

### Task 3: Implement and verify `U_RealDword` and `FLOAT32` / clamp helpers
**Description:** Create `U_RealDword`, `F_WordsToReal`, `F_RealToWords`, and `F_ClampReal` using Big-Endian `ABCD` word ordering, `NaN`/`±Infinity` protection, and `[0.0, 100.0]` clamping, then test them in CODESYS simulation.

**Acceptance Criteria:**
- [x] `F_RealToWords` and `F_WordsToReal` convert IEEE 754 `FLOAT32` in `ABCD` order without using `DWORD_TO_REAL`.
- [x] `F_WordsToReal` and `F_RealToWords` reject `NaN` and `±Infinity` safely (`xValid = FALSE` / `FALSE`).
- [x] `F_ClampReal` clamps values into `[rMin, rMax]` (including `NaN` and swapped-bound guards).

**Verification:**
- [x] Build succeeds: `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors.
- [x] Tests pass: `codesys_sim_test` (`7 passed, 0 failed`) verifies `80.0` ↔ `(16#42A0, 16#0000)`, `0.0`, `100.0`, `-12.5` round-trip, `NaN`/`±Inf` rejection, `F_ClampReal` boundaries, and `FB_ScadaModbusServer` data model startup.

**Dependencies:** Task 2  
**Files / Objects:** `plc-water-tank.project`, `plc-water-tank_src/` (`U_RealDword`, `F_WordsToReal`, `F_RealToWords`, `F_ClampReal`, `PRG_FloatHelperTests`)  
**Estimated Scope:** Small (5 ST objects)

---

## Checkpoint: Phase 1 Complete

- [x] FactoryForge sidecar address map verified on `127.0.0.1:5502`.
- [x] CODESYS compiles cleanly (`check_all: true, deep: true`) with `0` errors.
- [x] `codesys_sim_test` passes all `FLOAT32` `ABCD`, `NaN`/`Inf`, clamp, and server data-model cases (`7 passed, 0 failed`).
- [x] `export_sources` run for Git diffability (`plc-water-tank_src/`).
- [ ] Phase 1 PR merged to `main` (Issue `#1`).

---

## Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Sidecar started before FactoryForge scene opens | High (empty/wrong Modbus map) | Always open scene first and check sidecar stdout map before starting PLC comms. |
| Windows blocks or conflicts on TCP port `502` | High (SCADA server fails to bind) | Verify port `502` availability and local firewall rules when running live runtime tests in Phase 3. |
| Byte/word swap bug on x64 little-endian CODESYS | High (corrupted floats) | Verified with `80.0` = `(16#42A0, 16#0000)` and `-12.5` round-trips in `codesys_sim_test`. |
| ModbusFB client request starvation | Medium (missed FactoryForge polls) | `FB_SimModbusClient` runs one sequential request at a time in a 4-step cycle. |
