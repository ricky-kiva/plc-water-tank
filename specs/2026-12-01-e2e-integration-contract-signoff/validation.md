# Validation Criteria: Phase 3 — End-to-End Integration & Contract Sign-Off

**Plan:** [plan.md](plan.md) · **Requirements:** [requirements.md](requirements.md) · **Contract:** [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)

Phase 3 is complete and ready to merge into `main` when all checks below pass after the final edit.

---

## 1. Live End-to-End Test Matrix (`127.0.0.1:502` ↔ `CODESYS Control Win V3` ↔ `127.0.0.1:5502` ↔ FactoryForge)

All scenarios below must pass against the running 3D FactoryForge simulation and live `CODESYS Control Win V3` runtime:

| # | Scenario | Verification |
|---|---|---|
| 1 | **Boot & Heartbeat** | `SimCommsOk (1x3) = 1`, `MachineState (3x8) = 0`, `AlarmThreshold (4x4..5) = 0.0` raw / `80.0` effective, `PlcHeartbeat (3x10)` increments every `500 ms`. |
| 2 | **Start & Fill (`60%`)** | Write `Coil 0 = 1`, `FillCommand (4x0..1) = 60.0` via `FC 16`; `MachineState = 1`, `ActualFillOutput = 60.0`, FactoryForge `tank` fills, `TankLevel (3x0..1)` rises, `TankLevelRateOfChange (3x2..3) > 0`. |
| 3 | **High-Level Alarm** | Fill past `AlarmThreshold` (`80.0%` or lowered threshold via `FC 16`); `HighLevelAlarm (1x1) = 1`, `AlarmActive (1x2) = 1`, `AlarmCode (3x9) = 1`, FactoryForge `beacon.beacon` ON, `beacon.horn` OFF. |
| 4 | **Stop & Drain (`100%`)** | Lower/drain (`DrainCommand = 100.0`, `FillCommand = 0.0`); `ActualDrainOutput = 100.0`, `TankLevelRateOfChange < 0`, `HighLevelAlarm` clears below threshold; `Coil 0 = 0` → `MachineState = 0`, valve outputs `0.0%`. |
| 5 | **Seized-Valve Fault & Recovery** | Trigger `tank.fault` in FactoryForge while `RUNNING`; immediate `MachineState = 2 (FAULT)`, `ActualFillOutput = 0.0`, `ActualDrainOutput = 0.0`, `AlarmCode` bit 1 set, `beacon.horn` ON. Clear `tank.fault` while `Coil 0` stays `1` → `MachineState = 0 (STOPPED)`, requires `Coil 0: 0 -> 1` edge to restart. |
| 6 | **Clamping & `NaN` Guard** | Out-of-range `FillCommand`/`DrainCommand`/`AlarmThreshold` (`-10.0`, `150.0`) clamp to `0.0`/`100.0`; `NaN` resets `Fill`/`Drain` to `0.0` and retains valid `AlarmThreshold`; once synced, `AlarmThreshold = 0.0` is honored. |
| 7 | **Disconnect & Reconnect** | Stop/restart `factoryforge-sidecar` → `SimCommsOk` toggles `0 -> 1`. Disconnect/reconnect SCADA test client → PLC keeps running and returns consistent state/thresholds on reconnect read (`FC 01/02/03/04`). |

---

## 2. Build, Export & Contract Audit

- [ ] If any PLC changes were made during Task 1, `codesys` `compile` (`check_all: true, deep: true`) passes with **0 errors**, `codesys_sim_test` passes, and `export_sources` updates `plc-water-tank_src/`.
- [ ] Every address, type, unit, default, and behavior in [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) matches `GVL_IO`, `GVL_Process`, and live test behavior 1:1.

---

## 3. Final Git & Merge Gate

- [ ] All changes are on dedicated branch `feature/6-e2e-contract-signoff` (no direct commits on `main`).
- [ ] [specs/roadmap.md](../roadmap.md) Phases 1–3 and Checkpoints 1–3 are updated accurately.
- [ ] Phase 1 (`#1`), Phase 2 (`#4`), and Phase 3 (`#6`) PRs are reviewed and merged cleanly into `main`, issues closed, and completed branches deleted.
