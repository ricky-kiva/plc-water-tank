# Implementation Plan: Phase 3 — End-to-End Integration & Contract Sign-Off

**Source Specs:** [requirements.md](requirements.md) · [specs/roadmap.md](../roadmap.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#6` · Branch `feature/6-e2e-contract-signoff` (branched from `feature/4-core-plc-control`)

## Overview

Verify the compiled PLC application live against FactoryForge (`LevelTank` + `AlarmBeacon`) and an external Modbus TCP test client on `127.0.0.1:502`, fix any runtime integration discrepancies, and freeze [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) for the companion WPF SCADA repository.

---

## Task Group 1: Live End-to-End Runtime Verification

### Task 1: Run live FactoryForge + CODESYS Control Win V3 + Modbus TCP verification
**Description:** Open [tank_level_monitoring.json](../../simulation/tank_level_monitoring.json) in FactoryForge, launch `factoryforge-sidecar connect --driver modbus-tcp -o port 5502`, deploy/run `plc-water-tank.project` on `CODESYS Control Win V3` (`127.0.0.1:502`), and run an automated external Modbus TCP test script exercising every contract signal, alarm, fault recovery, clamping, and disconnect/reconnect scenario.

**Acceptance Criteria:**
- [x] `SimCommsOk` (`1x3`) reports `TRUE` with live `TankLevel` and `TankLevelRateOfChange` updating from FactoryForge physics (`LevelTank`).
- [x] Every contract scenario passes end-to-end (startup defaults, `500 ms` `PlcHeartbeat`, Fill/Drain `FLOAT32 ABCD` control, `HighLevelAlarm` + `AlarmBeacon`, `TankFault` → `FAULT (2)` → `STOPPED (0)` recovery, `0–100%` clamping, `NaN` rejection, and disconnect/reconnect recovery).
- [x] Any runtime issues found in CODESYS are fixed, recompiled (`check_all: true, deep: true`), re-exported (`export_sources`), and re-verified against live FactoryForge. (Zero PLC runtime defects found; no PLC code edits required.)

**Verification:**
- [x] Recorded pass output from the external Modbus TCP verification script (`scripts/verify_modbus_e2e.py --auto-fault`) against live `CODESYS Control Win V3` + FactoryForge.
- [x] Confirmed FactoryForge `LevelTank` fill/drain and `AlarmBeacon` (`beacon.beacon`, `beacon.horn`) tag behavior in live sidecar logs.

**Dependencies:** Phase 2 (`feature/4-core-plc-control`)  
**Files / Artifacts:** `plc-water-tank.project`, `plc-water-tank_src/` (only if runtime fixes needed), verification test script / log  
**Estimated Scope:** Small (live verification + targeted fixes if any)

---

## Task Group 2: Contract Freeze & Final Merge Gate

### Task 2: Audit and freeze `PLC_SCADA_Integration_Contract.md` and complete Phase 3 sign-off
**Description:** Audit `GVL_IO`, `GVL_Process`, `FB_SimModbusClient`, `FB_ScadaModbusServer`, and `PLC_PRG` Actions 1:1 against [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md), confirm zero discrepancies (addresses, scaling, defaults, word order, reconnection rules), update [specs/roadmap.md](../roadmap.md), and complete PR/merge cleanup.

**Acceptance Criteria:**
- [x] Zero discrepancies between [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) and the live-verified CODESYS implementation.
- [x] [specs/roadmap.md](../roadmap.md) and Phase 3 validation checklists are checked off.
- [ ] All feature PRs (Phases 1–3) are reviewed and merged cleanly to `main` per [AGENTS.md](../../AGENTS.md) Section 4.

**Verification:**
- [x] Side-by-side audit table in [validation.md](validation.md) signed off against `GVL_IO` and live test results.
- [ ] Clean `git status` and merged `main` branch ready for the WPF SCADA/HMI repository.

**Dependencies:** Task 1  
**Files / Artifacts:** `docs/contract/PLC_SCADA_Integration_Contract.md`, `specs/roadmap.md`, `specs/2026-12-01-e2e-integration-contract-signoff/validation.md`  
**Estimated Scope:** Small (audit + docs + PR merge)

---

## Checkpoint: Phase 3 Complete (1-Day Target Met)

- [x] Live FactoryForge ↔ CODESYS Control Win V3 ↔ external Modbus TCP client tests pass 100%.
- [x] `PLC_SCADA_Integration_Contract.md` frozen with zero discrepancies.
- [ ] Phases 1–3 merged to `main` and issues `#1`, `#4`, `#6` closed.

---

## Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| `CODESYS Control Win V3` Windows service not running or port `502` blocked | High (SCADA test client cannot connect) | Verify `CODESYS Control Win V3` service state and local firewall / port `502` binding before running test script. |
| Sidecar launched before FactoryForge scene opens | High (empty or shifted `5502` register map) | Open `simulation/tank_level_monitoring.json` first, launch sidecar, and verify stdout tag addresses match `GVL_IO`. |
| Unlicensed CODESYS Control Win V3 2-hour runtime limit expires mid-test | Medium (PLC stops communicating) | Restart runtime if needed before running the verification script. |
| Test harness POUs (`PRG_FloatHelperTests`, `PRG_ControlLogicTests`) interfere on `MainTask` | Low (test harnesses use isolated local vars, `xTestServer = FALSE`) | Confirm neither test POU touches `GVL_IO`/`GVL_Process` or binds port `502` during live execution. |
