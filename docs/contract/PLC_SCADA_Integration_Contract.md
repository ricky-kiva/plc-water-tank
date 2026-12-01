# PLC–SCADA Integration Contract

**System:** Simple Tank Level Monitoring & Control System  
**Contract Version:** 1.0  
**Transport Protocol:** Modbus TCP  
**PLC Side:** CODESYS V3.5 (`CODESYS Control Win V3`)  
**SCADA Side:** WPF / C# (.NET 10) Desktop Application  

> **Purpose:** This standalone contract defines everything required to implement the **WPF SCADA/HMI** side without access to the CODESYS PLC repository or knowledge of PLC internals. Both repositories must treat this document as the single source of truth for Modbus TCP communication.

---

## 1. Modbus TCP Connection Configuration

| Parameter | Value | Notes |
|---|---|---|
| **Protocol** | Modbus TCP (RFC / Modbus Application Protocol v1.1b) | Standard MBAP header + PDU |
| **PLC Role** | **Modbus TCP Server (Slave)** | Listens continuously while PLC runtime is running |
| **SCADA Role** | **Modbus TCP Client (Master)** | Initiates TCP connection and polls/writes PLC |
| **PLC IP Address** | `127.0.0.1` (default) | Localhost for development/simulation; must be configurable in SCADA configuration |
| **TCP Port** | `502` (default) | Standard Modbus TCP port; configurable in SCADA configuration |
| **Unit ID (Slave ID)** | `1` | Fixed Unit Identifier in MBAP header |
| **Connection Timeout** | `2000 ms` (recommended) | TCP connect and per-request response timeout |
| **Memory Areas** | Non-overlapping Discrete & Register Areas | Coils (`0x`), Discrete Inputs (`1x`), Input Registers (`3x`), and Holding Registers (`4x`) are strictly separate; bit tables do **not** overlay register words |

---

## 2. Data Representation, Scaling & Word Ordering

### 2.1 Boolean Signals (`BOOL`)
- **Discrete Inputs (`1x`, FC `02`)** and **Coils (`0x`, FC `01` / `05` / `15`)**:
  - `TRUE` = `1` (`0xFF00` in FC `05` wire format)
  - `FALSE` = `0` (`0x0000` in FC `05` wire format)

### 2.2 Unsigned 16-Bit Integers (`UINT16`)
- Occupies **1 consecutive 16-bit register**.
- Standard Modbus big-endian byte order (high byte first on the wire).

### 2.3 32-Bit Floating-Point Values (`FLOAT32` / IEEE 754 Single-Precision)
- Occupies **2 consecutive 16-bit registers**.
- **Byte & Word Order:** **Big-Endian, Most Significant Word First (`ABCD`)**:
  - `Register[N]` (lower address) = High 16-bit word (`bits 31..16`, bytes `AB`)
  - `Register[N+1]` (higher address) = Low 16-bit word (`bits 15..0`, bytes `CD`)
- **Engineering Units:** All analog level, command, and threshold values are transmitted directly in **engineering units (`%` or `%/s`)** with scale factor `1.0` (no integer scaling multiplier).
- **Worked Encoding Example (`80.0%`):**
  - IEEE 754 `80.0f` = `0x42A00000`
  - `Register[N]` = `0x42A0`
  - `Register[N+1]` = `0x0000`
- **Atomic Multi-Register Write Rule (CRITICAL):**
  - Whenever SCADA writes a `FLOAT32` value (`FillCommand`, `DrainCommand`, `AlarmThreshold`), it **MUST** use **Function Code `16` (Write Multiple Registers)** with register count = `2` in a single request.
  - **NEVER** split a `FLOAT32` write into two separate Function Code `06` (Write Single Register) calls, to prevent torn half-updated floats on PLC scan boundaries.

---

## 3. Complete Modbus Register Mapping

> **Addressing Convention:** All **Protocol Address** values below are **0-based** (the exact integer passed to Modbus libraries such as `NModbus`, `FluentModbus`, or `pymodbus`). The **Modicon Reference** column is provided for cross-checking tools that use 1-based notation.

### 3.1 PLC → SCADA (Read-Only from SCADA)

#### A. Discrete Inputs (`1x` — Function Code `02`: Read Discrete Inputs)

| Protocol Addr | Modicon Ref | Signal Name | Type | Active Value (`1`) | Inactive Value (`0`) | Description |
|---|---|---|---|---|---|---|
| `0` | `10001` | `TankFault` | `BOOL` | Fault active | Normal | `TRUE` when the simulated Level Tank reports a seized-valve fault (`tank.fault = TRUE`). |
| `1` | `10002` | `HighLevelAlarm` | `BOOL` | Alarm active | Normal | `TRUE` when `TankLevel >= AlarmThreshold`. |
| `2` | `10003` | `AlarmActive` | `BOOL` | Alarm active | No alarm | Overall alarm status (`TankFault OR HighLevelAlarm`). Matches the physical/3D Alarm Beacon state. |
| `3` | `10004` | `SimCommsOk` | `BOOL` | Link healthy | Link down | Diagnostic bit: `TRUE` when PLC ↔ FactoryForge simulation link is healthy; `FALSE` if simulation I/O communication fails. |

#### B. Input Registers (`3x` — Function Code `04`: Read Input Registers)

| Start Addr | Regs | Modicon Ref | Signal Name | Data Type | Units / Valid Range | Description |
|---|---|---|---|---|---|---|
| `0` | 2 (`0`–`1`) | `30001`–`30002` | `TankLevel` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | Current tank water level percentage acquired from the simulation. |
| `2` | 2 (`2`–`3`) | `30003`–`30004` | `TankLevelRateOfChange` | `FLOAT32` (`ABCD`) | `%/s` (signed) | Real-time tank level rate of change (`dLevel/dt`) calculated by the PLC. Positive = rising, negative = falling, `0.0` = steady. |
| `4` | 2 (`4`–`5`) | `30005`–`30006` | `ActualFillOutput` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | Actual fill valve opening command currently output by the PLC to the tank (always `0.0` when `MachineState <> RUNNING`). |
| `6` | 2 (`6`–`7`) | `30007`–`30008` | `ActualDrainOutput` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | Actual drain valve opening command currently output by the PLC to the tank (always `0.0` when `MachineState <> RUNNING`). |
| `8` | 1 (`8`) | `30009` | `MachineState` | `UINT16` | Enum (`0`, `1`, `2`) | Current PLC state machine state (see Section 5). |
| `9` | 1 (`9`) | `30010` | `AlarmCode` | `UINT16` | Bitmask (`0` – `3`) | Detailed alarm bitmask (see Section 6). |
| `10` | 1 (`10`) | `30011` | `PlcHeartbeat` | `UINT16` | `0` – `65535` (wrapping) | Monotonically incrementing counter updated by the PLC every `500 ms` to verify PLC logic liveness. |

---

### 3.2 SCADA → PLC (Read/Write Commands & Configuration)

#### C. Coils (`0x` — Function Codes `01` Read Coils, `05` Write Single Coil, `15` Write Multiple Coils)

| Protocol Addr | Modicon Ref | Signal Name | Type | Default | Semantics |
|---|---|---|---|---|---|
| `0` | `00001` | `MachineCommand` | `BOOL` | `FALSE` (`0`) | Operator Start/Stop command (`TRUE` = Start request, `FALSE` = Stop request). See Section 5 for edge/fault rules. |

#### D. Holding Registers (`4x` — Function Codes `03` Read Holding Registers, `16` Write Multiple Registers)

| Start Addr | Regs | Modicon Ref | Signal Name | Data Type | Units / Valid Range | Startup Default | Description |
|---|---|---|---|---|---|---|---|
| `0` | 2 (`0`–`1`) | `40001`–`40002` | `FillCommand` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | `0.0` | Desired fill valve opening (%) from SCADA Fill slider. Pressing Fill OFF in SCADA must immediately write `0.0`. |
| `2` | 2 (`2`–`3`) | `40003`–`40004` | `DrainCommand` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | `0.0` | Desired drain valve opening (%) from SCADA Drain slider. Pressing Drain OFF in SCADA must immediately write `0.0`. |
| `4` | 2 (`4`–`5`) | `40005`–`40006` | `AlarmThreshold` | `FLOAT32` (`ABCD`) | `%` (`0.0` – `100.0`) | `80.0` | High-Level Alarm threshold (%) configured from SCADA. PLC evaluates `TankLevel >= AlarmThreshold`. |

---

## 4. PLC Update Cycle & SCADA Polling Expectations

| Concern | Specification |
|---|---|
| **PLC Scan Cycle** | Deterministic cyclic task (`20 ms` – `50 ms`). Inputs, state machine, rate-of-change, alarm evaluation, and outputs execute every scan. |
| **Recommended SCADA Poll Interval** | `200 ms` – `500 ms` (recommended: `250 ms`). |
| **Batch Reads (Recommended)** | In each poll cycle, SCADA should perform at most 4 compact reads: FC `02` (`addr=0, count=4`), FC `04` (`addr=0, count=11`), FC `01` (`addr=0, count=1`), and optionally FC `03` (`addr=0, count=6`) on startup/reconnect. |
| **Write Latency & Throttling** | Button actions (Start/Stop, Fill OFF, Drain OFF) should trigger an immediate write. Continuous slider drags (`FillCommand`, `DrainCommand`, `AlarmThreshold`) should be throttled/debounced (e.g. every `100 ms` – `150 ms` plus final release value) to avoid flooding the socket. |
| **SQLite Logging Alignment** | WPF logs one snapshot every `10 seconds` using the latest polled values (`TankLevel`, `FillCommand`, `DrainCommand`, `TankFault`, `AlarmActive`). Do **not** block the Modbus poll loop on database writes. |

---

## 5. Machine State Machine Representation & Rules

### 5.1 `MachineState` Enumeration (`Input Register 8` / `30009`)

| Value | State Name | Meaning | PLC Valve Outputs (`ActualFillOutput`, `ActualDrainOutput`) |
|---|---|---|---|
| `0` | `STOPPED` | Machine idle / stopped safely | Forced to `0.0%` regardless of `FillCommand` / `DrainCommand` |
| `1` | `RUNNING` | Machine operating normally | Follows clamped `FillCommand` and `DrainCommand` (`0.0` – `100.0%`) |
| `2` | `FAULT` | Critical fault active (`TankFault = TRUE`) | Forced to `0.0%` immediately |

### 5.2 State Transitions & Edge Rules

```text
           TankFault = TRUE
   ┌───────────────────────────────┐
   │                               ▼
STOPPED ──(Start Rising Edge)──► RUNNING ──(TankFault = TRUE)──► FAULT
   ▲                               │                               │
   │       MachineCommand = FALSE  │                               │
   └───────────────────────────────┘                               │
   ▲                                                               │
   └──────────────────(TankFault = FALSE: auto-clear)──────────────┘
```

1. **Start Request (`STOPPED → RUNNING`):**
   - Requires a **rising edge (`FALSE → TRUE`)** on `MachineCommand` (Coil `0`) while `TankFault = FALSE`.
   - Holding `MachineCommand = TRUE` across a fault does **not** restart the machine.
2. **Stop Request (`RUNNING → STOPPED`):**
   - Triggered immediately when `MachineCommand = FALSE`.
   - `ActualFillOutput` and `ActualDrainOutput` immediately become `0.0%`.
   - Note: `FillCommand` and `DrainCommand` Holding Registers retain their slider setpoints unless SCADA explicitly writes `0.0` (e.g., via OFF buttons).
3. **Fault Trip (`STOPPED` or `RUNNING → FAULT`):**
   - Triggered immediately when `TankFault = TRUE`.
   - `ActualFillOutput` and `ActualDrainOutput` are forced to `0.0%`.
   - *Physical Note:* In the simulation, a seized valve fault causes the physical tank valve to hold its last opening even when the PLC commands `0.0%`. Therefore, `TankLevel` may continue changing during `FAULT`—SCADA should display live `TankLevel` honestly and never assume `0.0%` valve command means zero flow during a `TankFault`.
4. **Fault Recovery (`FAULT → STOPPED`, Auto-Clearing):**
   - When `TankFault` returns to `FALSE`, the PLC **automatically transitions from `FAULT` to `STOPPED`** (never directly to `RUNNING`).
   - **SCADA UI Synchronization Requirement:** When SCADA observes `MachineState = 2 (FAULT)` or a transition from `FAULT` to `STOPPED`, SCADA should reset its Start/Stop control state to Stopped (and write `MachineCommand = FALSE` if its local toggle was `TRUE`) so the operator must perform an intentional Start action (`FALSE → TRUE`) to resume `RUNNING`.

---

## 6. Alarm & Fault Representation

### 6.1 Alarm Signals

| Condition | Trigger | `HighLevelAlarm` (`1x1`) | `TankFault` (`1x0`) | `AlarmActive` (`1x2`) | `AlarmCode` (`3x9`) | Simulation Beacon |
|---|---|---|---|---|---|---|
| Normal | `TankLevel < AlarmThreshold` AND `NOT TankFault` | `0` | `0` | `0` | `0` (`0b00`) | Beacon OFF, Horn OFF |
| High-Level Alarm only | `TankLevel >= AlarmThreshold` AND `NOT TankFault` | `1` | `0` | `1` | `1` (`0b01`) | Beacon ON, Horn OFF |
| Tank Fault Alarm only | `TankLevel < AlarmThreshold` AND `TankFault` | `0` | `1` | `1` | `2` (`0b10`) | Beacon ON, Horn ON |
| Both Alarms active | `TankLevel >= AlarmThreshold` AND `TankFault` | `1` | `1` | `1` | `3` (`0b11`) | Beacon ON, Horn ON |

- **Note on High-Level Alarm:** `HighLevelAlarm` is evaluated continuously by the PLC regardless of whether `MachineState` is `STOPPED`, `RUNNING`, or `FAULT`. A High-Level Alarm **annunciates** (`AlarmActive = TRUE`, Beacon ON) and is reflected in SCADA; it does **not** force `MachineState` into `FAULT` (so the operator can keep the machine `RUNNING` and use `DrainCommand` to lower the tank level below `AlarmThreshold`!).
- **Single Source of Truth:** SCADA must **not** independently evaluate `TankLevel >= AlarmThreshold` to drive its Alarm Status indicator—it must read `AlarmActive`, `HighLevelAlarm`, `TankFault`, and `AlarmCode` from the PLC.

---

## 7. Startup Defaults, Invalid Commands & Communication Recovery

### 7.1 Initial / Startup Values (After PLC Boot)

| Signal | Direction | PLC Boot Default | Notes |
|---|---|---|---|
| `MachineState` | PLC → SCADA | `0` (`STOPPED`) | Unless `TankFault` is already `TRUE` at boot (`2` `FAULT`) |
| `MachineCommand` | SCADA → PLC | `FALSE` (`0`) | Must be explicitly commanded `TRUE` after startup |
| `FillCommand` | SCADA → PLC | `0.0` % | Both fill and drain start closed |
| `DrainCommand` | SCADA → PLC | `0.0` % | Both fill and drain start closed |
| `AlarmThreshold` | SCADA → PLC | `80.0` % (effective) | Holding Register `40005–40006` starts at `0.0` in raw PLC Modbus memory until first write. PLC defaults internally to `80.0%` until SCADA writes the initial threshold (`80.0` on connect). Once synced, explicit `0.0%` writes are honored. |

### 7.2 Safe Handling of Invalid or Out-of-Range Commands

| Input Scenario | PLC Behavior | SCADA Expectation |
|---|---|---|
| `FillCommand < 0.0` or `> 100.0` | Clamped to `[0.0, 100.0]` | SCADA UI sliders should enforce `0–100`; PLC guarantees safe clamping |
| `DrainCommand < 0.0` or `> 100.0` | Clamped to `[0.0, 100.0]` | SCADA UI sliders should enforce `0–100`; PLC guarantees safe clamping |
| `AlarmThreshold < 0.0` or `> 100.0` | Clamped to `[0.0, 100.0]` | SCADA UI slider should enforce `0–100`; PLC guarantees safe clamping |
| `NaN` or `±Infinity` in any `FLOAT32` | Rejected safely: `FillCommand` / `DrainCommand` fallback to `0.0%`; `AlarmThreshold` falls back to last valid threshold (or `80.0%`) | SCADA must never transmit `NaN`/`Infinity` |
| Start requested (`MachineCommand = TRUE`) while `FAULT` | Ignored; `MachineState` remains `2 (FAULT)`, outputs stay `0.0%` | SCADA reflects `MachineState = 2 (FAULT)` and disables/syncs Start state |

### 7.3 Communication Interruption Behavior (SCADA ↔ PLC)

- **Detection on SCADA Side:**
  - Trigger a communication failure (`ModbusCommunicationException`) if a Modbus TCP read/write fails, times out (`> 2000 ms`), or `PlcHeartbeat` (`Input Register 10` / `30011`) remains unchanged for **`> 3000 ms`** (`6` missed heartbeat ticks).
  - Mark SCADA connection status as **Disconnected**, surface non-blocking error feedback to the operator, and **stop recording misleading "live" rows** (or clearly avoid logging stale cached values as fresh PLC reads) until reconnected.
- **PLC Behavior During SCADA Disconnect:**
  - The PLC continues executing autonomously to protect the plant:
    - `TankFault` trips `FAULT` and zeroes `ActualFillOutput` / `ActualDrainOutput` immediately.
    - `HighLevelAlarm` and `AlarmBeacon` continue updating based on live `TankLevel` and `AlarmThreshold`.
    - Last valid `MachineState` (`STOPPED` or `RUNNING`) and last valid `FillCommand` / `DrainCommand` / `AlarmThreshold` are retained (the PLC does not wipe `AlarmThreshold` on temporary SCADA polling gaps).

### 7.4 Communication Recovery Behavior

When SCADA establishes or re-establishes TCP connection to `127.0.0.1:502` (Unit ID `1`):

1. **Read Current PLC State First:** Read Discrete Inputs (`0..3`), Input Registers (`0..10`), Coil (`0`), and Holding Registers (`0..5`) before sending any control commands.
2. **Initialize `AlarmThreshold` If Unsynced:**
   - If `Holding Registers 4..5` (`AlarmThreshold`) reads `0.0` on initial startup (no prior write since PLC boot), SCADA writes the default `80.0` (or user's persisted threshold) via FC `16`.
   - If `Holding Registers 4..5` already holds a non-zero configured value (reconnecting to an already-running PLC), SCADA adopts/displays the PLC's active threshold rather than silently overwriting it.
3. **Synchronize UI State:**
   - Update Start/Stop button state to match `MachineState` (`1 = RUNNING` -> Running, `0 = STOPPED` or `2 = FAULT` -> Not Running). If `MachineState <> 1` while `Coil 0` is `TRUE`, write `Coil 0 = FALSE` to clear any stale Start latch.
   - Sync Fill/Drain sliders to the PLC's current `FillCommand` / `DrainCommand` Holding Registers.
4. **Resume Periodic Polling:** Resume `250 ms` polling loop and `10 s` SQLite logging.

---

## 8. Quick Verification Checklist for WPF SCADA Developers

- [ ] TCP target defaults to `127.0.0.1:502`, Unit ID `1`, configurable via app settings.
- [ ] `FLOAT32` encoder/decoder uses **Big-Endian MSW-first (`ABCD`)** across 2 registers.
- [ ] All `FLOAT32` writes (`FillCommand`, `DrainCommand`, `AlarmThreshold`) use **FC `16`** (`count = 2`).
- [ ] `HighLevelAlarm`, `TankFault`, and `AlarmActive` are read from PLC Discrete Inputs (`1x0..1x2`), not recomputed locally.
- [ ] Fill OFF and Drain OFF buttons immediately write `0.0` to `40001–40002` and `40003–40004` respectively.
- [ ] Reconnect sequence reads PLC registers before writing commands and handles `PlcHeartbeat` staleness (`> 3000 ms`).
