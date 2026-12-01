# Phase 2 Requirements: Core PLC Control, State Machine & Alarm Logic

**Source:** [specs/roadmap.md](../roadmap.md) (Phase 2) · [specs/mission.md](../mission.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#4` · Branch `feature/4-core-plc-control`

---

## 1. Scope

### In Scope
- Function Blocks in `plc-water-tank.project`:
  - `FB_TankMonitor`: Level validation/clamping (`0.0–100.0 %`) and rate-of-change (`%/s`) calculation.
  - `FB_AlarmManager`: `HighLevelAlarm`, `TankFault`, `AlarmActive`, `nAlarmCode`, and `AlarmBeacon` (`xBeaconOn`, `xHornOn`) logic.
  - `FB_MachineStateMachine`: `STOPPED` / `RUNNING` / `FAULT` transitions and valve command gating.
- `PLC_PRG` cyclic execution (`MainTask`, `20 ms`) structured with Actions:
  - `A_ReadInputs` (FactoryForge + SCADA register unpacking, `NaN`/range guards, `AlarmThreshold` boot sync)
  - `A_ProcessControl` (FB calls + `500 ms` `PlcHeartbeat` increment)
  - `A_WriteOutputs` (FactoryForge + SCADA register/coil packing)
- Automated simulation verification (`Tests/PRG_ControlLogicTests`) via `codesys_sim_test` and ST export to `plc-water-tank_src/`.

### Out of Scope
- Live runtime test against FactoryForge 3D + `factoryforge-sidecar` + external Modbus client (Phase 3).
- WPF/C# SCADA application, SQLite logging, and custom FactoryForge parts.

---

## 2. Context & Current Project State

Phase 1 (`feature/1-simulation-modbus-foundation`) established the project foundation in `plc-water-tank.project` and `plc-water-tank_src/`:
- `MainTask`: Cyclic `20 ms`, calling `PLC_PRG` (currently empty) and `PRG_FloatHelperTests`.
- `DUTs`: `E_MachineState` (`STOPPED := 0`, `RUNNING := 1`, `FAULT := 2`), `U_RealDword`.
- `GVLs`: `GVL_IO` (FactoryForge client buffers + `stScadaDataModel` server tables) and `GVL_Process` (all process/command/output globals including `xThresholdSynced`).
- `Functions`: `F_WordsToReal`, `F_RealToWords`, `F_ClampReal`.
- `FBs`: `FB_SimModbusClient` (`127.0.0.1:5502`), `FB_ScadaModbusServer` (`127.0.0.1:502`).

---

## 3. Technical Decisions & Critical Rules

### `FB_TankMonitor` (Level & Rate of Change)
- **Level clamping:** Guard `rRawTankLevel` (`xLevelValid`) and clamp to `[0.0, 100.0]` via `F_ClampReal`. Retain last valid level if `xLevelValid = FALSE`.
- **Rate of change (`%/s`):** Compute `dLevel / dt` over a deterministic `500 ms` (`T#500MS`) sample period (`TON` timer) with first-scan initialization (`rPrevLevel := rTankLevel`, `rLevelRateOfChange := 0.0`) so startup values do not spike. Output `0.0 %/s` at steady state (with small deadband, e.g., `ABS(rDelta) < 0.001`, optional/clean for exact steady zero).

### `FB_AlarmManager` (Alarms & Beacon)
- **Continuous evaluation:** Evaluate alarms in every `MachineState` (`STOPPED`, `RUNNING`, `FAULT`). `HighLevelAlarm` annunciates only and does **not** trip `FAULT`.
- **Rules & bitmask:**
  - `xHighLevelAlarm := (rTankLevel >= rAlarmThreshold)`
  - `xAlarmActive := xHighLevelAlarm OR xTankFault`
  - `nAlarmCode`: `Bit 0` (`1`) = `xHighLevelAlarm`, `Bit 1` (`2`) = `xTankFault` (`0..3`).
  - `xBeaconOn := xAlarmActive` (`beacon.beacon`); `xHornOn := xTankFault` (`beacon.horn` — ON only on `TankFault`, per Contract Section 6).

### `FB_MachineStateMachine` (States & Valve Gating)
- **Priority & transitions:**
  1. `ANY -> FAULT`: Immediate whenever `xTankFault = TRUE`.
  2. `FAULT -> STOPPED`: Immediate auto-clear when `xTankFault = FALSE` (never directly to `RUNNING`, even if `xMachineCommand = TRUE`).
  3. `STOPPED -> RUNNING`: Requires a rising edge (`R_TRIG` `FALSE -> TRUE`) on `xMachineCommand` while `NOT xTankFault`.
  4. `RUNNING -> STOPPED`: Immediate when `xMachineCommand = FALSE`.
- **Valve output gating:**
  - When `eState = E_MachineState.RUNNING`: `rActualFillOutput := F_ClampReal(rFillCommand, 0.0, 100.0)` and `rActualDrainOutput := F_ClampReal(rDrainCommand, 0.0, 100.0)`.
  - Otherwise (`STOPPED` or `FAULT`): force both `rActualFillOutput := 0.0` and `rActualDrainOutput := 0.0`.

### `PLC_PRG` Actions, Startup Defaults & Validation
- **Modbus execution:** `PLC_PRG` owns `fbSimClient : FB_SimModbusClient` and `fbScadaServer : FB_ScadaModbusServer`, executed every scan.
- **Input validation (`A_ReadInputs`):**
  - `FillCommand` (`4x0..1`) / `DrainCommand` (`4x2..3`): if `F_WordsToReal` sets `xValid = FALSE` (`NaN`/`±Inf`), reset command to `0.0%`; otherwise clamp to `[0.0, 100.0]`.
  - `AlarmThreshold` (`4x4..5`): raw Modbus registers boot at `(0, 0)`. Keep `GVL_Process.rAlarmThreshold := 80.0` while `NOT xThresholdSynced`. Set `xThresholdSynced := TRUE` once `(wMsw <> 0) OR (wLsw <> 0)` with `xValid = TRUE`. Once synced, honor `0.0–100.0 %` (including explicit `0.0`); reject `NaN`/`±Inf` by keeping the last valid threshold (`rFallback := GVL_Process.rAlarmThreshold`).
- **Heartbeat (`A_ProcessControl`):** Increment `GVL_Process.nPlcHeartbeat` (`UINT`, wraps `65535 -> 0`) once every `500 ms` via `TON`.
- **Output mapping (`A_WriteOutputs`):** Pack all `GVL_Process` outputs into `GVL_IO` (`axSimCoils`, `anSimHoldingRegs` with `tank.drain` at `4x0..1` and `tank.fill` at `4x2..3`, `axScadaDiscreteInputs[0..3]`, and `anScadaInputRegs[0..10]`).
- **Code conventions:** Structured Text only, Hungarian prefixes (`x`, `n`, `w`, `r`, `e`, `fb`, `ton`), no `DWORD_TO_REAL`.
