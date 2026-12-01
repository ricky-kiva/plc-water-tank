# Phase 1 Requirements: Simulation Setup & Modbus I/O Foundation

**Source:** [specs/roadmap.md](../roadmap.md) (Phase 1) · [specs/mission.md](../mission.md) · [specs/tech-stack.md](../tech-stack.md) · [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)  
**Tracking:** GitHub Issue `#1` · Branch `feature/1-simulation-modbus-foundation`

---

## 1. Scope

### In Scope
- FactoryForge 3D scene (`tank` `LevelTank` + `beacon` `AlarmBeacon`) saved in `simulation/` at project root, and `factoryforge-sidecar` Modbus TCP address verification on `127.0.0.1:5502`.
- CODESYS Modbus TCP communication in [plc-water-tank.project](../../plc-water-tank.project) via `ModbusFB` (`4.5.0.0`, approved library addition):
  - `FB_SimModbusClient` (`ModbusFB.ClientTCP` + sequential `ClientRequest*` cycle → `127.0.0.1:5502`)
  - `FB_ScadaModbusServer` (`ModbusFB.ServerTCP` + `GVL_IO.stScadaDataModel` → `127.0.0.1:502`, strictly separated `0x`/`1x`/`3x`/`4x` tables)
- CODESYS application foundation objects:
  - DUTs: `E_MachineState`, `U_RealDword`
  - GVLs: `GVL_IO`, `GVL_Process`
  - Functions: `F_WordsToReal`, `F_RealToWords`, `F_ClampReal`
  - Test harness: `Tests/PRG_FloatHelperTests`
- Buffer & data-model mappings in `GVL_IO` for all FactoryForge tags and all SCADA contract registers.

### Out of Scope
- Control Function Blocks (`FB_TankMonitor`, `FB_AlarmManager`, `FB_MachineStateMachine`) and `PLC_PRG` control actions (Phase 2).
- Live end-to-end runtime testing across FactoryForge + CODESYS Control Win V3 + external Modbus client (Phase 3).
- WPF/C# SCADA application, SQLite logging, and custom FactoryForge parts.

---

## 2. Context & Current Project State

`plc-water-tank.project` currently contains only the default `Device` (`3.5.22.40`), `Application`, `MainTask` (`Cyclic`, `t#20ms`, calling `PLC_PRG`), and standard base libraries (`IoStandard`, `3SLicense`, `CAA Device Diagnosis`, `Standard`, `BreakpointLogging`). No Ethernet, Modbus TCP devices, DUTs, GVLs, or helper functions exist yet.

---

## 3. Technical Decisions & Critical Rules

### FactoryForge & Sidecar (`127.0.0.1:5502`)
- **Engineering signal mode:** Keep `LevelTank` `Signal` and `Output Signal` in default engineering mode (`0.0–100.0 %`, `Float`), not `s7_raw` or `ma_4_20`.
- **Startup order:** Open the FactoryForge scene **before** launching `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` because the sidecar assigns Modbus addresses once at startup in alphabetical tag-id order per register type.
- **Expected FactoryForge Modbus map (`tank` + `beacon`):**
  - Coils (`0x`, PLC writes): `0` = `beacon.beacon`, `1` = `beacon.horn`
  - Discrete Inputs (`1x`, PLC reads): `0` = `tank.fault`
  - Input Registers (`3x`, PLC reads): `0..1` = `tank.level` (`FLOAT32 ABCD`)
  - Holding Registers (`4x`, PLC writes): `0..1` = `tank.drain` (`FLOAT32 ABCD`), `2..3` = `tank.fill` (`FLOAT32 ABCD`)

### CODESYS SCADA Modbus Server (`127.0.0.1:502`)
- **Non-overlapping memory areas:** `GVL_IO.stScadaDataModel` (`ModbusFB.TableDefinitions`) configures four independent memory arrays so Coils (`0x`), Discrete Inputs (`1x`), Input Registers (`3x`), and Holding Registers (`4x`) never overlay.
- **No watchdog zeroing:** `ModbusFB.ServerTCP` does not zero Holding Registers on polling gaps (`tInactivityInfoTime := 0`).
- **SCADA register layout:** Must match `docs/contract/PLC_SCADA_Integration_Contract.md` exactly:
  - Discrete Inputs (`1x`): `0` `TankFault`, `1` `HighLevelAlarm`, `2` `AlarmActive`, `3` `SimCommsOk`
  - Input Registers (`3x`): `0..1` `TankLevel`, `2..3` `TankLevelRateOfChange`, `4..5` `ActualFillOutput`, `6..7` `ActualDrainOutput`, `8` `MachineState`, `9` `AlarmCode`, `10` `PlcHeartbeat`
  - Coils (`0x`): `0` `MachineCommand`
  - Holding Registers (`4x`): `0..1` `FillCommand`, `2..3` `DrainCommand`, `4..5` `AlarmThreshold`

### Data Types, Word Order & Safety Helpers
- **Big-Endian MSW-first (`ABCD`):** Both FactoryForge and the SCADA contract encode `FLOAT32` across 2 consecutive 16-bit registers with `Reg[0]` = high word (`bits 31..16`) and `Reg[1]` = low word (`bits 15..0`), scale `1.0`.
- **Bit reinterpretation rule:** Never use `DWORD_TO_REAL` to unpack Modbus `FLOAT32` bits (IEC 61131-3 converts integer value rather than bit pattern). Use `U_RealDword` (`UNION` of `REAL` and `DWORD`) with explicit `SHR`/`AND` word splitting/joining for little-endian `CODESYS Control Win V3`.
- **Invalid float & range protection:**
  - `F_WordsToReal` must check IEEE 754 `NaN`/`±Infinity` (all-ones exponent `16#7F800000`) and return a safe fallback (`rFallback` input) with `xValid = FALSE` when invalid.
  - `F_ClampReal` must clamp values to `[rMin, rMax]` (`0.0–100.0` for valve commands and `AlarmThreshold`).
- **Naming & style:** IEC 61131-3 Structured Text only; Hungarian prefixes (`x` BOOL, `n` UINT/INT, `w` WORD, `dw` DWORD, `r` REAL, `e` ENUM).
