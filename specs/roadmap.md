# Implementation Roadmap (1-Day Lean Plan)

**Source Specs:** [specs/mission.md](mission.md) · [specs/tech-stack.md](tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../PLC_SCADA_Integration_Contract.md)

**Target:** Complete, verify, and sign off the entire PLC program and FactoryForge integration within **one day** using **3 lean phases**. Each phase ends with a concrete verification checkpoint before moving on.

> **Git Workflow Note:** Per [AGENTS.md](../AGENTS.md) Section 4, track each phase/task with an issue and dedicated branch before merging to `main`.

---

## Dependency Overview

```text
Phase 1: FactoryForge Scene + CODESYS Modbus I/O & Float Helpers
    │
    ▼
Phase 2: State Machine, Tank Monitor, Alarm Manager & PLC_PRG Actions
    │
    ▼
Phase 3: Simulation Tests, Live FactoryForge End-to-End & Contract Verification
```

---

## Phase 1: Simulation Setup & Modbus I/O Foundation

**Goal:** Establish live Modbus TCP plumbing on both sides (CODESYS ↔ FactoryForge and CODESYS ↔ SCADA registers) plus verified IEEE 754 `REAL` packing/unpacking helpers.

- [x] **Task 1.1: Set up FactoryForge custom scene & verify sidecar Modbus map**
  - **Description:** Create/save the FactoryForge 3D scene containing `LevelTank` (named `tank`, engineering mode `0–100%`) and `AlarmBeacon` (named `beacon`). Launch `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` after opening the scene and record the exact printed Modbus address map.
  - **Acceptance Criteria:**
    - Scene contains `tank` (`LevelTank`) and `beacon` (`AlarmBeacon`).
    - Sidecar starts cleanly on `127.0.0.1:5502` and prints expected tag map (`beacon.beacon`, `beacon.horn`, `tank.fault`, `tank.level`, `tank.drain`, `tank.fill`).
  - **Verification:** Manual check of sidecar stdout address map against `specs/tech-stack.md`.
  - **Scope:** Small (FactoryForge scene file + sidecar verification).
  - **Dependencies:** None.

- [x] **Task 1.2: Configure CODESYS Modbus TCP Client, Server & `GVL_IO` / `DUTs` / Float Helpers**
  - **Description:** Add `Modbus_TCP_Client` + `FactoryForge_Sidecar` (`127.0.0.1:5502`) and `SCADA_Modbus_Server` (`127.0.0.1:502`, Unit ID `1`, Discrete Bit Areas enabled) in `plc-water-tank.project`. Create `E_MachineState`, `U_RealDword`, `F_WordsToReal`, `F_RealToWords`, `F_ClampReal`, `GVL_IO`, and `GVL_Process`.
  - **Acceptance Criteria:**
    - `SCADA_Modbus_Server` channel layout matches `PLC_SCADA_Integration_Contract.md` (Coils `0`, Discrete Inputs `0–3`, Input Registers `0–10`, Holding Registers `0–5`).
    - `F_WordsToReal` / `F_RealToWords` preserve exact Big-Endian ABCD IEEE 754 bit patterns and guard against `NaN`/`Inf`.
  - **Verification:** CODESYS `compile` (`check_all: true, deep: true`) passes with 0 errors; `codesys_sim_test` verifies `F_RealToWords(80.0)` → `(16#42A0, 16#0000)` and `F_WordsToReal(16#42A0, 16#0000)` → `80.0`, plus `NaN` fallback.
  - **Scope:** Medium (devices + GVLs + DUTs + helper functions).
  - **Dependencies:** Task 1.1 (confirmed FactoryForge sidecar map).

### Checkpoint 1: Foundation Ready
- [x] FactoryForge sidecar runs cleanly on `127.0.0.1:5502`.
- [x] CODESYS project compiles with 0 errors and IEEE 754 Big-Endian float conversion passes `codesys_sim_test`.

---

## Phase 2: Core PLC Control, State Machine & Alarm Logic

**Goal:** Implement all deterministic PLC control, rate-of-change calculation, state machine safety transitions, and alarm/beacon handling using modular Function Blocks and `PLC_PRG` Actions.

- [x] **Task 2.1: Implement `FB_TankMonitor` and `FB_AlarmManager`**
  - **Description:** Implement `FB_TankMonitor` to validate/clamp `rTankLevel` (`0.0–100.0%`) and compute `rLevelRateOfChange` (`%/s`) over a deterministic sample interval (e.g., `200 ms` or `500 ms` moving/filtered delta so discrete simulation ticks yield smooth `%/s` readings). Implement `FB_AlarmManager` to evaluate `HighLevelAlarm` (`TankLevel >= AlarmThreshold`), `TankFault`, `AlarmActive`, `nAlarmCode`, and `AlarmBeacon` (`beacon.beacon`, `beacon.horn`).
  - **Acceptance Criteria:**
    - `FB_TankMonitor` outputs `0.0 %/s` at steady state and positive/negative `%/s` while filling/draining.
    - `FB_AlarmManager` handles startup `AlarmThreshold = 80.0%` default before first SCADA write and accepts `0.0–100.0%` once synced.
    - `AlarmActive` drives `beacon.beacon`; `TankFault` / `AlarmActive` drives `beacon.horn` as specified in `PLC_SCADA_Integration_Contract.md`.
  - **Verification:** `codesys_sim_test` verifies rate calculation, threshold crossing (`79.9%` vs `80.0%`), and fault alarm behavior.
  - **Scope:** Small (2 FBs).
  - **Dependencies:** Task 1.2.

- [x] **Task 2.2: Implement `FB_MachineStateMachine` and `PLC_PRG` Actions**
  - **Description:** Implement `FB_MachineStateMachine` with states `STOPPED (0)`, `RUNNING (1)`, `FAULT (2)`. Enforce rising-edge Start (`STOPPED -> RUNNING` only when `NOT xTankFault`), Stop (`RUNNING -> STOPPED`), immediate Fault trip (`ANY -> FAULT` when `xTankFault = TRUE`), and auto-clear (`FAULT -> STOPPED` when `xTankFault = FALSE`, never directly to `RUNNING`). Gate `ActualFillOutput` and `ActualDrainOutput` to `0.0%` whenever `eState <> RUNNING`. Wire everything in `PLC_PRG` using three clean Actions: `A_ReadInputs`, `A_ProcessControl`, `A_WriteOutputs`, plus `PlcHeartbeat` counter.
  - **Acceptance Criteria:**
    - `PLC_PRG` delegates to `A_ReadInputs`, `A_ProcessControl`, `A_WriteOutputs` and calls `FB_TankMonitor`, `FB_MachineStateMachine`, `FB_AlarmManager`.
    - Invalid/out-of-range `FillCommand` / `DrainCommand` / `AlarmThreshold` values are safely clamped (`0.0–100.0%`).
    - When `TankFault` clears while `MachineCommand` coil is still `TRUE`, PLC transitions to `STOPPED` and waits for a fresh `FALSE -> TRUE` Start transition.
  - **Verification:** `compile` passes with 0 errors; `codesys_sim_test` proves all state transitions, valve gating, and fault-clear safety.
  - **Scope:** Medium (`FB_MachineStateMachine` + `PLC_PRG` + Actions).
  - **Dependencies:** Task 2.1.

### Checkpoint 2: Core PLC Logic Verified in Simulation
- [x] CODESYS builds cleanly (`check_all: true, deep: true`) with 0 errors.
- [x] Automated `codesys_sim_test` suite passes all normal, boundary, clamping, and fault-recovery cases.

---

## Phase 3: End-to-End Integration & Contract Sign-Off

**Goal:** Prove live runtime communication across FactoryForge ↔ CODESYS Control Win V3 ↔ external Modbus TCP client, and finalize `PLC_SCADA_Integration_Contract.md`.

- [x] **Task 3.1: Live FactoryForge + CODESYS Control Win V3 + Modbus Client Verification**
  - **Description:** Start FactoryForge (`tank` + `beacon` scene) + `factoryforge-sidecar` (`127.0.0.1:5502`), run the compiled application on `CODESYS Control Win V3` (`127.0.0.1:502`), and exercise every register in `PLC_SCADA_Integration_Contract.md` using a lightweight Modbus TCP test script (simulating SCADA):
    1. Verify startup defaults (`MachineState = 0`, `AlarmThreshold` behavior, `PlcHeartbeat` incrementing).
    2. Command Start (`Coil 0 = TRUE`), Fill `60%` (`HR 0..1`), verify FactoryForge tank fills, `TankLevel` and positive `RateOfChange` update.
    3. Trigger High-Level Alarm (fill past `80%` or lower threshold), verify `HighLevelAlarm`, `AlarmActive`, and FactoryForge `AlarmBeacon` activate.
    4. Trigger `TankFault` in FactoryForge, verify PLC immediately enters `FAULT (2)`, `ActualFillOutput`/`ActualDrainOutput` drop to `0.0%`, and clearing fault in FactoryForge returns PLC to `STOPPED (0)` (not `RUNNING`).
    5. Verify Drain `100%` + Fill/Drain OFF (`0.0%`) + out-of-range clamping + SCADA disconnect/reconnect recovery.
  - **Acceptance Criteria:**
    - Every register, coil, discrete input, unit, and state transition in `PLC_SCADA_Integration_Contract.md` behaves exactly as documented against the live 3D simulation.
  - **Verification:** Recorded test log / output from live Modbus TCP verification + FactoryForge observation.
  - **Scope:** Small (runtime verification & any final fixes).
  - **Dependencies:** Task 2.2.

- [x] **Task 3.2: Finalize & Freeze `PLC_SCADA_Integration_Contract.md`**
  - **Description:** Confirm `PLC_SCADA_Integration_Contract.md` matches the verified CODESYS implementation 1:1 (addresses, defaults, edge cases, reconnection behavior) and tag/merge to `main` so the WPF repository agents can build against a frozen contract.
  - **Acceptance Criteria:**
    - Zero discrepancies between `PLC_SCADA_Integration_Contract.md` and implemented CODESYS registers/logic.
    - All changes merged cleanly via PR per `AGENTS.md` Section 4.
  - **Verification:** Side-by-side audit of `GVL_IO` / `ModbusTCP Server Device` mapping vs `PLC_SCADA_Integration_Contract.md`.
  - **Scope:** Small (documentation audit & PR merge).
  - **Dependencies:** Task 3.1.

### Checkpoint 3: Project Complete (1-Day Target Met)
- [x] All acceptance criteria met end-to-end with CODESYS + FactoryForge.
- [x] `PLC_SCADA_Integration_Contract.md` frozen and ready for the WPF SCADA/HMI AI agents.
