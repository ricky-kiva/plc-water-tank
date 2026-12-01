# Validation Criteria: Phase 2 — Core PLC Control, State Machine & Alarm Logic

**Plan:** [plan.md](plan.md) · **Requirements:** [requirements.md](requirements.md) · **Contract:** [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)

Phase 2 is complete and ready to merge into `main` when all checks below pass after the final edit.

---

## 1. CODESYS Build & Architecture Check

- [x] `codesys` `compile` (`check_all: true, deep: true`) completes with **0 errors** (only the environment `No valid license is available` warning).
- [x] `plc-water-tank_src/` (via `export_sources`) contains:
  - `FBs/FB_TankMonitor.st`
  - `FBs/FB_AlarmManager.st`
  - `FBs/FB_MachineStateMachine.st`
  - `PLC_PRG.st` delegating to Actions `A_ReadInputs`, `A_ProcessControl`, `A_WriteOutputs`
  - `Tests/PRG_ControlLogicTests.st`

---

## 2. Automated Simulation Tests (`codesys_sim_test`)

Run `codesys_sim_test` on `Tests/PRG_ControlLogicTests` and verify **100% pass (0 failed)** across these scenarios (**verified: 9 passed, 0 failed** including Phase 1 regression & comms enable check):

| Category | Test Case | Expected Behavior |
|---|---|---|
| **Tank Monitor** | Steady level (`50.0%` across `>= 500 ms`) | `rTankLevel = 50.0`, `rLevelRateOfChange = 0.0 %/s` |
| **Tank Monitor** | Rising & falling level over `500 ms` | Positive `%/s` on fill, negative `%/s` on drain |
| **Tank Monitor** | Out-of-range (`-5.0%`, `120.0%`) & `xLevelValid = FALSE` | Clamped to `0.0%` / `100.0%`; last valid level retained on invalid input |
| **Alarm Manager** | `79.9%` vs `80.0%` at `AlarmThreshold = 80.0%` | `xHighLevelAlarm = FALSE` at `79.9%`; `TRUE` (`nAlarmCode = 1`, `xBeaconOn = TRUE`, `xHornOn = FALSE`) at `80.0%` |
| **Alarm Manager** | `xTankFault = TRUE` (with and without `HighLevelAlarm`) | `nAlarmCode = 2` (or `3`), `xAlarmActive = TRUE`, `xBeaconOn = TRUE`, `xHornOn = TRUE` |
| **State Machine** | Boot / Stop / Start rising edge (`FALSE -> TRUE`, no fault) | `STOPPED (0) -> RUNNING (1)`; valves follow clamped `FillCommand`/`DrainCommand` |
| **State Machine** | `RUNNING -> STOPPED` (`xMachineCommand := FALSE`) | Immediate `STOPPED (0)`; `rActualFillOutput = 0.0`, `rActualDrainOutput = 0.0` |
| **State Machine** | `Fault` trip while `RUNNING` (`xTankFault := TRUE`) | Immediate `FAULT (2)`; valves drop to `0.0%` |
| **State Machine** | `Fault` clear while `xMachineCommand` still `TRUE` | `FAULT (2) -> STOPPED (0)` (never `RUNNING`); requires fresh `FALSE -> TRUE` edge to start |
| **I/O & Contract** | Startup `AlarmThreshold` HR `(0, 0)` vs synced `65.0%` / `0.0%` + `NaN` guard | Uses `80.0%` until synced, honors `0.0%` after sync, rejects `NaN` (`Fill`/`Drain -> 0.0%`, keeps valid threshold) |
| **Heartbeat** | Cyclic execution across `>= 500 ms` | `nPlcHeartbeat` increments deterministically every `500 ms` |

---

## 3. Git & Merge Gate

- [x] All Phase 2 work is committed on `feature/4-control-state-machine-impl` (branched from `feature/4-core-plc-control`, no direct commits on `main`).
- [ ] [specs/roadmap.md](../roadmap.md) Phase 2 tasks and Checkpoint 2 are checked off once verified.
- [ ] Phase 1 (`#1`) is merged to `main`, and Phase 2 PR is opened against `main`, linked to Issue `#4`, reviewed, and merged cleanly.
