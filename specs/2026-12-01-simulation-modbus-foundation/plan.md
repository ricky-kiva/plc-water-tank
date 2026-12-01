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

## Task Group 2: CODESYS Modbus Devices, Data Types & Float Helpers

### Task 2: Configure CODESYS Modbus TCP devices, `DUTs`, and `GVLs`
**Description:** Add `Ethernet`, `Modbus_TCP_Client` → `FactoryForge_Sidecar` (`127.0.0.1:5502`), and `SCADA_Modbus_Server` (`127.0.0.1:502`, Unit ID `1`, Discrete Bit Areas enabled, watchdog handled) to `plc-water-tank.project`. Create `E_MachineState`, `GVL_IO`, and `GVL_Process`, and map all FactoryForge and SCADA contract I/O channels to `GVL_IO`.

**Acceptance Criteria:**
- [ ] Device tree contains configured `Modbus_TCP_Client` (`127.0.0.1:5502`) and `SCADA_Modbus_Server` (`127.0.0.1:502`, Unit ID `1`, Discrete Bit Areas enabled).
- [ ] All FactoryForge channels (`beacon.*`, `tank.*`) and SCADA contract channels (`1x0–1x3`, `3x0–3x10`, `0x0`, `4x0–4x5`) are mapped in `GVL_IO`.
- [ ] `E_MachineState` (`STOPPED := 0`, `RUNNING := 1`, `FAULT := 2`) and `GVL_Process` are created cleanly.

**Verification:**
- [ ] Build succeeds: `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors.
- [ ] Mapping check: `get_devices` confirms every expected channel is mapped to `GVL_IO`.

**Dependencies:** Task 1  
**Files / Objects:** `plc-water-tank.project` (`Ethernet`, `Modbus_TCP_Client`, `SCADA_Modbus_Server`, `E_MachineState`, `GVL_IO`, `GVL_Process`)  
**Estimated Scope:** Medium (device config + 3 ST objects)

### Task 3: Implement and verify `U_RealDword` and `FLOAT32` / clamp helpers
**Description:** Create `U_RealDword`, `F_WordsToReal`, `F_RealToWords`, and `F_ClampReal` using Big-Endian `ABCD` word ordering, `NaN`/`±Infinity` protection, and `[0.0, 100.0]` clamping, then test them in CODESYS simulation.

**Acceptance Criteria:**
- [ ] `F_RealToWords` and `F_WordsToReal` convert IEEE 754 `FLOAT32` in `ABCD` order without using `DWORD_TO_REAL`.
- [ ] `F_WordsToReal` rejects `NaN` and `±Infinity` and outputs `rFallback` (`xValid = FALSE`).
- [ ] `F_ClampReal` clamps values into `[rMin, rMax]`.

**Verification:**
- [ ] Build succeeds: `compile` (`check_all: true, deep: true`) passes with `0` errors.
- [ ] Tests pass: `codesys_sim_test` verifies `80.0` ↔ `(16#42A0, 16#0000)`, `0.0`, `100.0`, negative rate-of-change round-trip, `NaN`/`±Inf` fallback, and `F_ClampReal` boundaries.

**Dependencies:** Task 2  
**Files / Objects:** `plc-water-tank.project` (`U_RealDword`, `F_WordsToReal`, `F_RealToWords`, `F_ClampReal`)  
**Estimated Scope:** Small (4 ST objects)

---

## Checkpoint: Phase 1 Complete

- [ ] FactoryForge sidecar address map verified on `127.0.0.1:5502`.
- [ ] CODESYS compiles cleanly (`check_all: true, deep: true`) with `0` errors.
- [ ] `codesys_sim_test` passes all `FLOAT32` `ABCD`, `NaN`/`Inf`, and clamp cases.
- [ ] `export_sources` run for Git diffability and Phase 1 PR merged to `main` (Issue `#1`).

---

## Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Sidecar started before FactoryForge scene opens | High (empty/wrong Modbus map) | Always open scene first and check sidecar stdout map before configuring `FactoryForge_Sidecar`. |
| Windows blocks or conflicts on TCP port `502` | High (SCADA server fails to bind) | Verify port `502` availability and local firewall rules early during Task 2. |
| Byte/word swap bug on x64 little-endian CODESYS | High (corrupted floats) | Verify with `80.0` = `(16#42A0, 16#0000)` and negative float round-trips in `codesys_sim_test`. |
| Server watchdog zeroes `AlarmThreshold` | Medium (false high-level alarms) | Explicitly disable or configure `SCADA_Modbus_Server` watchdog during Task 2. |
