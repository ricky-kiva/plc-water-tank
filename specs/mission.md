# Mission: Simple Tank Level Monitoring & Control System (PLC)

## Why This Exists

Industrial water-filling and tank-level processes require deterministic, fail-safe control logic at the PLC layer before any operator interface can monitor or command them. Demonstrating SCADA/HMI concepts against mocked UI variables hides real physical dynamics—such as nonlinear Torricelli outflow and seized-valve faults where actuators ignore commands—that only surface when a real PLC executes against a physics-based plant simulation.

This repository (`plc-water-tank`) provides the **IEC 61131-3 PLC program and FactoryForge simulation integration** for the *Simple Tank Level Monitoring & Control System*.

## Vision

Deliver a clean, modular, deterministic CODESYS Structured Text (ST) PLC application that:

1. Connects directly to a 3D physics simulation (**FactoryForge**: `LevelTank` and `AlarmBeacon`) over Modbus TCP.
2. Owns all real-time control, rate-of-change calculation, state machine safety transitions (`STOPPED`, `RUNNING`, `FAULT`), and alarm evaluation.
3. Exposes a well-defined, unambiguous Modbus TCP server interface ([PLC_SCADA_Integration_Contract.md](../PLC_SCADA_Integration_Contract.md)) so an independently developed WPF SCADA/HMI application can monitor and control the plant with zero knowledge of PLC internals.

## Target Audience

- **PLC & Automation Engineers / Learners:** Studying clean Structured Text (ST) state machines, modular Function Blocks, POU Actions, and Modbus TCP I/O mapping in CODESYS V3.5.
- **SCADA / HMI Developers (and AI Agents):** Building the companion WPF/.NET 10 SCADA client against a realistic, deterministic PLC Modbus TCP server using `PLC_SCADA_Integration_Contract.md`.

## Scope

### In Scope (`plc-water-tank` Repository)

- CODESYS V3.5 PLC project (`plc-water-tank.project`) implemented in Structured Text (ST).
- State machine (`STOPPED`, `RUNNING`, `FAULT`) with explicit transition rules, safety interlocks, and auto-clearing `FAULT -> STOPPED` recovery once `TankFault` clears.
- Modular Function Blocks (FBs) and Main POU Actions for:
  - FactoryForge `LevelTank` (`tank.level`, `tank.fault`, `tank.fill`, `tank.drain`) I/O acquisition and command output.
  - Real-time tank level rate-of-change (`%/s`) calculation.
  - Configurable High-Level Alarm evaluation (default `80.0%`) and Tank Fault Alarm evaluation.
  - FactoryForge `AlarmBeacon` (`beacon.beacon`, `beacon.horn`) activation/deactivation.
- Dual Modbus TCP communication:
  - **Modbus TCP Client (Master):** Polls/writes `factoryforge-sidecar` (`127.0.0.1:5502`).
  - **Modbus TCP Server (Slave):** Serves the WPF SCADA/HMI client (`127.0.0.1:502`, Unit ID `1`).
- Formal PLC–SCADA interface specification in [PLC_SCADA_Integration_Contract.md](../PLC_SCADA_Integration_Contract.md).
- Verification via CODESYS simulation (`codesys_sim_test`) and live end-to-end tests with FactoryForge.

### Out of Scope (Explicitly Excluded)

The following components belong to a separate repository and are **excluded** from `plc-water-tank`:

- **WPF / C# (.NET 10) SCADA & HMI Application:** Bento Box UI, Fluent theme, MVVM (`CommunityToolkit.Mvvm`), DI, Service/Repository layers, SQLite 10-second historical logging, trend charts, and Settings/Database Backup dialog.
- **WPF Testing Strategy:** xUnit unit tests and Reqnroll BDD scenarios for the desktop client.
- **WPF CI/CD & Release Preparation:** GitHub Actions workflows and standalone Windows executable packaging/releases for the WPF application.
- **Unverified / Custom FactoryForge Parts:** Only FactoryForge's documented `LevelTank` and `AlarmBeacon` components are used; no custom Godot part authoring is in scope.

## Success Criteria

1. PLC project compiles cleanly in CODESYS V3.5 with zero errors.
2. PLC communicates reliably with FactoryForge (`LevelTank` + `AlarmBeacon`) via `factoryforge-sidecar --driver modbus-tcp` (`127.0.0.1:5502`).
3. PLC exposes every signal defined in [PLC_SCADA_Integration_Contract.md](../PLC_SCADA_Integration_Contract.md) on `127.0.0.1:502` (Unit ID `1`) with exact scaling, units, startup defaults (`AlarmThreshold = 80.0%`, `FillCommand = 0.0%`, `DrainCommand = 0.0%`), and IEEE 754 `FLOAT32` Big-Endian (ABCD) encoding.
4. State machine enforces `STOPPED`, `RUNNING`, and `FAULT` transitions:
   - Valves are forced to `0.0%` whenever `MachineState <> RUNNING`.
   - `TankFault = TRUE` immediately transitions `RUNNING -> FAULT` (or `STOPPED -> FAULT`), zeroes valve commands, and activates `AlarmBeacon`.
   - When `TankFault` returns to `FALSE`, `FAULT` auto-clears to `STOPPED` (never directly to `RUNNING`), requiring a fresh Start edge from SCADA.
5. `HighLevelAlarm` activates when `TankLevel >= AlarmThreshold` and triggers `AlarmBeacon` in FactoryForge as well as SCADA alarm flags.
6. All normal, boundary (`0%`, `100%`, out-of-range/NaN clamping), and fault scenarios pass verification in CODESYS simulation and live FactoryForge tests.
