# Tech Stack & Technical Constraints

## Core Technology Stack

| Layer / Concern | Technology / Standard | Notes |
|---|---|---|
| PLC Platform | CODESYS V3.5 (`CODESYS Control Win V3`) | Verified target in `CODESYS V3.5 SP22 Patch 4` via `codesys` MCP |
| PLC Language | IEC 61131-3 Structured Text (ST) | No graphical POUs (LD/FBD/CFC/SFC) for core logic |
| PLC Architecture | State Machine + Function Blocks + Actions | Modular FBs per responsibility; `PLC_PRG` organized via Actions |
| Plant Simulation | FactoryForge (`LevelTank`, `AlarmBeacon`) | Custom scene containing `LevelTank` (`tank`) and `AlarmBeacon` (`beacon`) |
| Simulation Bridge | `factoryforge-sidecar --driver modbus-tcp` | Runs as Modbus TCP Slave on `127.0.0.1:5502` |
| PLC ↔ Simulation | CODESYS `Modbus TCP Client` (`4.6.0.0`) + `Modbus TCP Server` (`4.6.0.0`) | Polls `127.0.0.1:5502` for FactoryForge tags |
| PLC ↔ SCADA | CODESYS `ModbusTCP Server Device` (`4.6.0.0`) | Listens on `127.0.0.1:502`, Unit ID `1`, Discrete Bit Areas enabled |
| Integration Contract | [PLC_SCADA_Integration_Contract.md](../PLC_SCADA_Integration_Contract.md) | Standalone source of truth shared with the WPF SCADA repository |

> **Scope Exclusion:** WPF / C# (.NET 10 LTS), `CommunityToolkit.Mvvm`, SQLite, xUnit, Reqnroll, and Windows executable CI/CD/GitHub Releases belong exclusively to the separate SCADA/HMI repository and are excluded here.

---

## Verified FactoryForge Component Reference

All FactoryForge details below are verified against the official FactoryForge documentation (`/malgaroshy-maker/factoryforge` via Context7).

### 1. `LevelTank` (Recommended Part Name: `tank`)

| Tag | Direction (PLC View) | Data Type | Engineering Range | Behavior & Constraints |
|---|---|---|---|---|
| `tank.fill` | PLC Writes (`TagKind.Output`) | `Float` (`REAL`) | `0.0` – `100.0` % | Fill valve opening percentage (`AnalogOutput`, default `FillRate = 18`). |
| `tank.drain` | PLC Writes (`TagKind.Output`) | `Float` (`REAL`) | `0.0` – `100.0` % | Drain valve opening percentage (`AnalogOutput`, default `DrainRate = 22`). Outflow follows Torricelli's law (nonlinear with level). |
| `tank.level` | PLC Reads (`TagKind.Input`) | `Float` (`REAL`) | `0.0` – `100.0` % | Current tank level as percentage of capacity (`AnalogSignal`). |
| `tank.fault` | PLC Reads (`TagKind.Input`) | `Bit` (`BOOL`) | `FALSE` / `TRUE` | Valve fault: when `TRUE`, a valve has seized and **holds its current opening regardless of PLC command**. Writing `0.0%` does not stop a seized valve in the 3D plant—monitoring `tank.level` / rate of change and raising `FAULT` + alarms is essential. |

- **Signal Mode Requirement:** Keep `LevelTank` `Signal` and `Output Signal` in default **engineering mode** (`0.0–100.0 %`, `Float`) rather than raw `s7_raw`/`ma_4_20` integer modes.

### 2. `AlarmBeacon` (Recommended Part Name: `beacon`)

| Tag | Direction (PLC View) | Data Type | Behavior & Constraints |
|---|---|---|---|
| `beacon.beacon` | PLC Writes (`TagKind.Output`) | `Bit` (`BOOL`) | Activates rotating `SpotLight3D` inside the frosted dome. |
| `beacon.horn` | PLC Writes (`TagKind.Output`) | `Bit` (`BOOL`) | Activates visual horn diaphragm pulsing & ring light (no audio output in FactoryForge). |

### 3. FactoryForge Sidecar (`modbus-tcp` Driver) Rules

- **Server/Slave Role:** `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` acts as a **Modbus TCP Slave** on `127.0.0.1:5502`. CODESYS acts as the **Modbus TCP Master (Client)**.
- **Sorted Tag-ID Addressing:** The sidecar assigns Modbus addresses once at startup in **alphabetical tag-id order** per register type. Always open the scene in FactoryForge **before** starting the sidecar, and verify the printed address map.
- **Expected Map for Scene with `beacon` (`AlarmBeacon`) + `tank` (`LevelTank`):**
  - Coils (`0x`, PLC writes): `0x0` = `beacon.beacon`, `0x1` = `beacon.horn`
  - Discrete Inputs (`1x`, PLC reads): `1x0` = `tank.fault`
  - Input Registers (`3x`, PLC reads): `3x0..3x1` = `tank.level` (`Float`, 2 registers)
  - Holding Registers (`4x`, PLC writes): `4x0..4x1` = `tank.drain` (`Float`, 2 registers), `4x2..4x3` = `tank.fill` (`Float`, 2 registers)
- **32-Bit Encoding:** FactoryForge `Float` (`REAL`) and `Int` (`DINT`) tags occupy **two consecutive 16-bit registers, big-endian, high word first (MSW at lower address, ABCD)**.
  - Do **not** use `DWORD_TO_REAL` directly (in IEC 61131-3 it converts the integer value rather than reinterpreting IEEE 754 bits). Reassemble/split `REAL` bit patterns explicitly using `MEM.MemMove` or a `UNION` (`REAL` ↔ `ARRAY[0..1] OF WORD` / `DWORD`) tested for x86/x64 little-endian CODESYS memory layout!

---

## CODESYS Modbus TCP Constraints

1. **Dual-Role Ethernet Configuration:**
   - Under `Ethernet` in the CODESYS device tree:
     - `Modbus_TCP_Client` (`type=88`) → `FactoryForge_Sidecar` (`Modbus TCP Server`, `type=89`, `127.0.0.1:5502`).
     - `SCADA_Modbus_Server` (`ModbusTCP Server Device`, `type=115`, `127.0.0.1:502`, Unit ID `1`).
2. **Discrete Bit Areas (Non-Overlapping):**
   - Enable **Discrete Bit Areas** on `ModbusTCP Server Device` so Coils (`0x`), Discrete Inputs (`1x`), Holding Registers (`4x`), and Input Registers (`3x`) occupy independent memory spaces without bit/word overlay corruption.
3. **32-Bit Float Byte/Word Order:**
   - CODESYS `Control Win V3 x64` runs on little-endian x86/x64. When splitting a `REAL` into two `WORD` registers for Big-Endian ABCD transmission (`Reg[0]` = MSW, `Reg[1]` = LSW), perform explicit bit/word extraction via `UNION` or `DWORD` shifting (`SHR(dw, 16)` for MSW, `dw AND 16#FFFF` for LSW) and verify in simulation with known IEEE 754 test vectors (e.g., `80.0` = `16#42A0` + `16#0000`).
4. **Watchdog on `ModbusTCP Server Device`:**
   - Configure or disable the built-in server communication watchdog deliberately so normal SCADA polling pauses do not silently zero `AlarmThreshold` in `%IW` registers.
5. **Windows Port 502 & Firewall:**
   - Port `502` on `127.0.0.1` is used for `CODESYS Control Win V3` (runs as a service). If Windows blocks port `502` or firewall prompts appear for `factoryforge-sidecar`, allow local/private access or verify socket binding early in Phase 1.

---

## Project Structure (CODESYS & Repo Layout)

```text
plc-water-tank/
├── AGENTS.md                          # Persistent agent rules & project context
├── PLC_SCADA_Integration_Contract.md  # Formal Modbus TCP contract for WPF repository
├── plc-water-tank.project             # CODESYS V3.5 project file
├── specs/
│   ├── mission.md                     # Constitution: why, vision, scope
│   ├── tech-stack.md                  # Constitution: stack, FactoryForge & CODESYS constraints
│   └── roadmap.md                     # Lean 1-day implementation plan
└── (exported ST sources via export_sources when implementing)
```

**Planned CODESYS Application Organization:**
- `GVLs/`:
  - `GVL_IO`: Raw Modbus I/O mapped channels (FactoryForge & SCADA).
  - `GVL_Process`: Scaled engineering variables, commands, state, alarms, diagnostics.
- `DUTs/`:
  - `E_MachineState` (`STOPPED := 0`, `RUNNING := 1`, `FAULT := 2`)
  - `U_RealDword` (`UNION` for safe IEEE 754 `REAL` ↔ `DWORD` bit conversion)
- `Functions/` (or `FBs/`):
  - `F_WordsToReal` / `F_RealToWords` (Big-Endian ABCD conversion + `NaN`/`Inf` guard)
  - `F_ClampReal` (range clamping helper)
  - `FB_TankMonitor` (level validation & rate-of-change `%/s` calculation)
  - `FB_MachineStateMachine` (`STOPPED` / `RUNNING` / `FAULT` transitions & valve gating)
  - `FB_AlarmManager` (High-Level Alarm, Tank Fault Alarm, `AlarmActive`, `AlarmCode`, `AlarmBeacon` output)
- `POUs/`:
  - `PLC_PRG` (cyclic MainTask, organized with Actions: `A_ReadInputs`, `A_ProcessControl`, `A_WriteOutputs`)

---

## Code Style (IEC 61131-3 Structured Text)

Follow consistent Hungarian/IEC prefix conventions (`x` BOOL, `n` INT/UINT/DINT, `w` WORD, `dw` DWORD, `r` REAL, `e` ENUM, `fb` Function Block instance, `t` TIME):

```iecst
FUNCTION_BLOCK FB_AlarmManager
VAR_INPUT
    rTankLevel      : REAL;  // Current tank level (%)
    rAlarmThreshold : REAL;  // Configured high-level threshold (%)
    xTankFault      : BOOL;  // FactoryForge seized-valve fault
END_VAR
VAR_OUTPUT
    xHighLevelAlarm : BOOL;  // TankLevel >= AlarmThreshold
    xAlarmActive    : BOOL;  // HighLevelAlarm OR TankFault
    nAlarmCode      : UINT;  // Bit 0: High-Level, Bit 1: Tank Fault
    xBeaconOn       : BOOL;  // AlarmBeacon.beacon output
    xHornOn         : BOOL;  // AlarmBeacon.horn output
END_VAR

xHighLevelAlarm := (rTankLevel >= rAlarmThreshold);
xAlarmActive := xHighLevelAlarm OR xTankFault;

nAlarmCode := 0;
IF xHighLevelAlarm THEN
    nAlarmCode := nAlarmCode OR 16#0001;
END_IF
IF xTankFault THEN
    nAlarmCode := nAlarmCode OR 16#0002;
END_IF

xBeaconOn := xAlarmActive;
xHornOn := xTankFault;
```

---

## Boundaries

- **Always:**
  - Read existing CODESYS objects via `codesys` MCP before editing.
  - Keep `PLC_SCADA_Integration_Contract.md` synchronized with any register or behavior change.
  - Compile (`compile` with `check_all: true, deep: true`) and test logic in `codesys_sim_test` + live FactoryForge after changes.
  - Follow the Git workflow in `AGENTS.md` Section 4 (issue → dedicated branch → implement & test → PR → merge & close).
- **Ask First:**
  - Any breaking change to `PLC_SCADA_Integration_Contract.md` (addresses, scaling, state enum values, word order).
  - Adding external CODESYS libraries beyond standard built-ins (`Standard`, `Util`, `Memory`, `IoDrvModbusTCP`).
- **Never:**
  - Write WPF/C#, SQLite, or desktop CI/CD code in this repository.
  - Assume compilation alone proves runtime correctness.
  - Use `DWORD_TO_REAL` to reinterpret IEEE 754 Modbus register bit patterns.
  - Allow `FAULT` to auto-transition directly to `RUNNING` when `TankFault` clears.
