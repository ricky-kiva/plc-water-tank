# Validation Criteria: Phase 3 — End-to-End Integration & Contract Sign-Off

**Plan:** [plan.md](plan.md) · **Requirements:** [requirements.md](requirements.md) · **Contract:** [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)

Phase 3 is complete and ready to merge into `main` when all checks below pass after the final edit.

---

## 1. Live End-to-End Test Matrix (`127.0.0.1:502` ↔ `CODESYS Control Win V3` ↔ `127.0.0.1:5502` ↔ FactoryForge)

All 7 scenarios below passed against live `CODESYS Control Win V3` + `factoryforge-sidecar` + FactoryForge (`python -B scripts/verify_modbus_e2e.py --auto-fault`, exit code `0`):

| # | Scenario | Verification |
|---|---|---|
| 1 | **Boot & Heartbeat** | `SimCommsOk (1x3) = 1`, `MachineState (3x8) = 0`, `AlarmThreshold (4x4..5) = 0.0` raw / `80.0` effective, `PlcHeartbeat (3x10)` increments every `500 ms` (`1032 -> 1034`). |
| 2 | **Start & Fill (`60%`)** | Write `Coil 0 = 1`, `FillCommand (4x0..1) = 60.0` via `FC 16`; `MachineState = 1`, `ActualFillOutput = 60.0`, FactoryForge `tank` fills, `TankLevel (3x0..1)` rises, `TankLevelRateOfChange (3x2..3) = +5.08 %/s`. |
| 3 | **High-Level Alarm** | Triggered `HighLevelAlarm` (`7.92% >= 5.0%`); `HighLevelAlarm (1x1) = 1`, `AlarmActive (1x2) = 1`, `AlarmCode (3x9) = 1`, FactoryForge `beacon=1`, `horn=0`. |
| 4 | **Stop & Drain (`100%`)** | `DrainCommand = 100.0`, `FillCommand = 0.0`; `ActualDrainOutput = 100.0`, `TankLevelRateOfChange = -9.55 %/s`, `HighLevelAlarm` clears below threshold; `Coil 0 = 0` → `MachineState = 0`, valve outputs `0.0%`. |
| 5 | **Seized-Valve Fault & Recovery** | Forced `tank.fault` in FactoryForge while `RUNNING`; immediate `MachineState = 2 (FAULT)`, `ActualFillOutput = 0.0`, `ActualDrainOutput = 0.0`, `AlarmCode = 2`. Cleared `tank.fault` while `Coil 0` stayed `1` → `MachineState = 0 (STOPPED)`, restarted on `0 -> 1` edge (`State = 1`). |
| 6 | **Clamping & `NaN` Guard** | Out-of-range `FillCommand`/`DrainCommand` (`150.0`, `-10.0`) clamped to `100.0`/`0.0`; `NaN` reset `FillCommand` to `0.0` and retained `AlarmThreshold = 80.0`; synced `AlarmThreshold = 0.0` honored. |
| 7 | **Disconnect & Reconnect** | Stopped/restarted `factoryforge-sidecar` → `SimCommsOk` toggled `0 -> 1`. Disconnected/reconnected SCADA test client → PLC retained `MachineState = 1`, `FillCommand = 45.0`, `AlarmThreshold = 80.0`. |

---

## 2. Build, Export & Contract Audit

- [x] No PLC code changes were required during Task 1; Phase 2 build (`compile` `check_all: true, deep: true`, `0` errors) and `codesys_sim_test` (`9 passed, 0 failed`) remain valid.
- [x] Every address, type, unit, default, and behavior in [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) matches `GVL_IO`, `GVL_Process`, and live test behavior 1:1 (contract marked Frozen).

---

## 3. Final Git & Merge Gate

- [x] All Phase 3 changes are on dedicated sub-branch `feature/6-e2e-verification-signoff` (branched from `feature/6-e2e-contract-signoff`, no direct commits on `main`).
- [x] [specs/roadmap.md](../roadmap.md) Phases 1–3 implementation/verification items are checked off.
- [ ] Phase 1 (`#1`), Phase 2 (`#4`), and Phase 3 (`#6`) PRs are reviewed and merged cleanly into `main`, issues closed, and completed branches deleted.
