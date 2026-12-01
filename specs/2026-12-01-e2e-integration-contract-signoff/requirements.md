# Phase 3 Requirements: End-to-End Integration & Contract Sign-Off

**Source:** [specs/roadmap.md](../roadmap.md) (Phase 3) · [specs/mission.md](../mission.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#6` · Branch `feature/6-e2e-contract-signoff`

---

## 1. Scope

### In Scope
- Live runtime execution on `CODESYS Control Win V3` (`127.0.0.1:502`, Unit ID `1`) connected to FactoryForge ([tank_level_monitoring.json](../../simulation/tank_level_monitoring.json)) via `factoryforge-sidecar --driver modbus-tcp` (`127.0.0.1:5502`).
- External Modbus TCP test client verification of every coil, discrete input, input register, holding register, `FLOAT32 ABCD` encoding, state transition, alarm/beacon behavior, input clamping/`NaN` guard, and disconnect/reconnect recovery.
- Targeted runtime fixes in `plc-water-tank.project` (if live testing uncovers any timing, ModbusFB, or mapping issue) plus re-export via `export_sources`.
- 1:1 audit and freeze of [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) and final merge sign-off on `main`.

### Out of Scope
- WPF / C# (.NET 10) SCADA application, SQLite logging, xUnit/Reqnroll tests, and desktop CI/CD.
- New FactoryForge scenes or custom Godot parts.

---

## 2. Context & Current Project State

Phases 1 and 2 (`feature/1-simulation-modbus-foundation` and `feature/4-core-plc-control`) implemented and verified in `codesys_sim_test`:
- FactoryForge scene `simulation/tank_level_monitoring.json` (`tank` `LevelTank` + `beacon` `AlarmBeacon`).
- `GVL_IO` (`stScadaDataModel` + FactoryForge client buffers) and `GVL_Process`.
- `FB_SimModbusClient` (`127.0.0.1:5502`), `FB_ScadaModbusServer` (`127.0.0.1:502`), `FB_TankMonitor`, `FB_AlarmManager`, `FB_MachineStateMachine`.
- `PLC_PRG` (`A_ReadInputs`, `A_ProcessControl`, `A_WriteOutputs`) on `MainTask` (`20 ms`).
- All Phase 1–2 unit/integration checks passed in `codesys_sim_test` (`7/7` and `9/9`), but live communication against `CODESYS Control Win V3` and FactoryForge has not yet been executed end-to-end.

---

## 3. Technical Decisions & Critical Rules

### Live Startup & Network Topology
- **Required startup order:**
  1. Open `simulation/tank_level_monitoring.json` in FactoryForge (`LevelTank` in engineering mode `0.0–100.0 %`).
  2. Start `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` and verify stdout map (`0x0=beacon.beacon`, `0x1=beacon.horn`, `1x0=tank.fault`, `3x0..1=tank.level`, `4x0..1=tank.drain`, `4x2..3=tank.fill`).
  3. Start `CODESYS Control Win V3` and run `plc-water-tank.project` (`PLC_PRG.xEnableComms = TRUE`).
  4. Run the external Modbus TCP test client against `127.0.0.1:502` (Unit ID `1`), using `FC 16` (`count = 2`) for all `FLOAT32` writes.

### Contract Behavior Under Live Physics
- **Torricelli drain & seized-valve fault:** Because `LevelTank` outflow follows Torricelli's law and `tank.fault = TRUE` freezes the physical valve opening regardless of PLC commands (`0.0%`), live tests must verify `TankLevel` / `TankLevelRateOfChange` track real simulation dynamics even during `FAULT`.
- **State & alarm synchronization:**
  - `HighLevelAlarm` (`1x1`) does not trip `FAULT`; operator can drain while `RUNNING`.
  - `TankFault` (`1x0`) immediately trips `FAULT (2)`, drops `ActualFillOutput`/`ActualDrainOutput` to `0.0%`, and activates both `beacon.beacon` and `beacon.horn`.
  - Clearing `TankFault` while `Coil 0` remains `TRUE` returns `MachineState` to `STOPPED (0)` (never directly to `RUNNING`).
- **Link & reconnect resilience:**
  - Stopping `factoryforge-sidecar` must set `SimCommsOk` (`1x3`) to `FALSE` (`FB_SimModbusClient` retries every `1 s` and restores `SimCommsOk = TRUE` on restart).
  - Disconnecting/reconnecting the external SCADA client must preserve PLC autonomous control and active `AlarmThreshold` / `MachineState`.

### Contract Sign-Off Rules
- **Zero drift:** Any behavioral nuance discovered during live execution must either be fixed in PLC code or documented explicitly in [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md) before freezing.
- **Keep contract standalone:** Do not reference PLC internal symbol names (`GVL_IO`, `FB_*`) inside `PLC_SCADA_Integration_Contract.md`.
