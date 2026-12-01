# Implementation Plan: Phase 2 — Core PLC Control, State Machine & Alarm Logic

**Source Specs:** [requirements.md](requirements.md) · [specs/roadmap.md](../roadmap.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#4` · Branch `feature/4-core-plc-control` (branched from `feature/1-simulation-modbus-foundation`)

## Overview

Implement all deterministic tank monitoring, alarm evaluation, state machine safety transitions, and `PLC_PRG` I/O wiring in two lean sequential task groups, verified with `compile` and `codesys_sim_test` before Phase 3 live FactoryForge testing.

---

## Task Group 1: Tank Monitoring & Alarm Management

### Task 1: Implement `FB_TankMonitor` and `FB_AlarmManager`
**Description:** Create `FB_TankMonitor` to clamp/validate `rTankLevel` (`0.0–100.0 %`) and calculate `rLevelRateOfChange` (`%/s`) over a deterministic `500 ms` sample interval, and `FB_AlarmManager` to evaluate `HighLevelAlarm`, `TankFault`, `AlarmActive`, `nAlarmCode`, and `AlarmBeacon` outputs (`xBeaconOn`, `xHornOn`).

**Acceptance Criteria:**
- [x] `FB_TankMonitor` initializes baseline level on first scan (no startup `%/s` spike), outputs `0.0 %/s` at steady state, and reports accurate signed `%/s` during fill/drain changes.
- [x] `FB_AlarmManager` sets `xHighLevelAlarm := (rTankLevel >= rAlarmThreshold)`, `xAlarmActive := xHighLevelAlarm OR xTankFault`, and `nAlarmCode` bits (`0` = High-Level, `1` = Tank Fault).
- [x] `xBeaconOn` tracks `xAlarmActive`; `xHornOn` tracks `xTankFault` per [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) Section 6.

**Verification:**
- [x] Build succeeds: `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors.
- [x] Unit simulation checks pass in `codesys_sim_test` (`79.9%` vs `80.0%` threshold, fault bitmask `0..3`, steady/rising/falling `%/s`, invalid/out-of-range level clamping).

**Dependencies:** Phase 1 (`GVL_Process`, `F_ClampReal`)  
**Files / Objects:** `plc-water-tank.project`, `plc-water-tank_src/FBs/FB_TankMonitor.st`, `plc-water-tank_src/FBs/FB_AlarmManager.st`  
**Estimated Scope:** Small (2 FBs)

---

## Task Group 2: State Machine, `PLC_PRG` Actions & Simulation Verification

### Task 2: Implement `FB_MachineStateMachine` and wire `PLC_PRG` Actions
**Description:** Create `FB_MachineStateMachine` (`STOPPED`, `RUNNING`, `FAULT`) with rising-edge Start, immediate `FAULT` trip, `FAULT -> STOPPED` auto-clear, and valve `0.0%` gating. Implement `PLC_PRG` using Actions `A_ReadInputs`, `A_ProcessControl`, and `A_WriteOutputs`, driving `FB_SimModbusClient`, `FB_ScadaModbusServer`, `PlcHeartbeat` (`500 ms`), and startup `AlarmThreshold` sync (`80.0%` default before first SCADA write).

**Acceptance Criteria:**
- [x] `STOPPED -> RUNNING` requires a `FALSE -> TRUE` edge on `xMachineCommand` with `NOT xTankFault`; `FAULT -> STOPPED` auto-clears when `xTankFault = FALSE` even if `xMachineCommand = TRUE`.
- [x] `rActualFillOutput` and `rActualDrainOutput` are forced to `0.0%` whenever `eState <> E_MachineState.RUNNING`, and clamped to `[0.0, 100.0]` when `RUNNING`.
- [x] `PLC_PRG` delegates cleanly to `A_ReadInputs`, `A_ProcessControl`, and `A_WriteOutputs`, guards `NaN`/`±Inf` SCADA writes per Contract Section 7.2, and increments `nPlcHeartbeat` every `500 ms`.

**Verification:**
- [x] Build succeeds: `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors.
- [x] `PLC_PRG` action structure and `GVL_IO` ↔ `GVL_Process` mapping verified via `export_sources`.

**Dependencies:** Task 1 (`FB_TankMonitor`, `FB_AlarmManager`)  
**Files / Objects:** `plc-water-tank.project`, `plc-water-tank_src/FBs/FB_MachineStateMachine.st`, `plc-water-tank_src/PLC_PRG.st` (+ Actions)  
**Estimated Scope:** Medium (1 FB + `PLC_PRG` + 3 Actions)

### Task 3: Add and run `PRG_ControlLogicTests` in `codesys_sim_test`
**Description:** Create `Tests/PRG_ControlLogicTests` covering all Phase 2 FBs, state transitions, valve gating, rate-of-change calculation, `NaN`/out-of-range input guards, and threshold sync/heartbeat logic, then run `codesys_sim_test` and `export_sources`.

**Acceptance Criteria:**
- [x] Every test case in [validation.md](validation.md) passes (`0` failures) in `codesys_sim_test`.
- [x] `export_sources` exports all Phase 2 ST files cleanly to `plc-water-tank_src/`.

**Verification:**
- [x] `codesys` `compile` (`check_all: true, deep: true`) passes with `0` errors (only the environment `No valid license is available` warning).
- [x] `codesys_sim_test` reports 100% pass across all Phase 2 scenarios.

**Dependencies:** Task 2  
**Files / Objects:** `plc-water-tank.project`, `plc-water-tank_src/Tests/PRG_ControlLogicTests.st`  
**Estimated Scope:** Small (1 test POU + `export_sources`)

---

## Checkpoint: Phase 2 Complete

- [x] CODESYS compiles cleanly (`check_all: true, deep: true`) with `0` errors.
- [x] `codesys_sim_test` passes all Phase 2 normal, boundary, clamping, and fault-recovery scenarios.
- [x] `export_sources` updated in `plc-water-tank_src/`.
- [ ] Phase 2 PR opened and merged to `main` (Issue `#4`, after Phase 1 `#1` merges).

---

## Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Startup level jump causes fake initial `%/s` spike | Medium (false initial RoC reading) | `FB_TankMonitor` initializes `rPrevLevel := rClampedLevel` on first scan with `rLevelRateOfChange := 0.0`. |
| `MachineCommand` left `TRUE` after `FAULT` restarts tank unexpectedly | High (unsafe auto-restart) | Use `R_TRIG` in `FB_MachineStateMachine` and only allow `STOPPED -> RUNNING` on a fresh `FALSE -> TRUE` edge. |
| `AlarmThreshold` `0.0` at raw Modbus boot triggers constant alarm | High (false high-level alarm) | Keep `xThresholdSynced` flag in `GVL_Process`; default to `80.0%` until first non-zero SCADA write, then honor `0.0–100.0%`. |
| `NaN`/`±Inf` in SCADA Holding Registers corrupts outputs | High (invalid actuator/alarm values) | Validate with `F_WordsToReal` (`xValid`) before clamping; reset invalid `Fill`/`Drain` to `0.0` and keep last valid `AlarmThreshold`. |
