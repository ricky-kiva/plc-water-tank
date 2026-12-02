<p align="center">
  <img src="docs/assets/readme-logo-1-1-c.png" alt="PLC Program 4 Simple Water Tank" width="192">
</p>

<h1 align="center">PLC Program 4 Simple Water Tank</h1>

<p align="center">
  <a href="https://www.codesys.com/"><img src="https://img.shields.io/badge/CODESYS-V3.5-800000" alt="CODESYS V3.5"></a>
  <a href="https://en.wikipedia.org/wiki/IEC_61131-3"><img src="https://img.shields.io/badge/IEC%2061131--3-ST-2B5B84" alt="IEC 61131-3"></a>
  <a href="https://www.modbus.org/"><img src="https://img.shields.io/badge/Protocol-Modbus%20TCP-FF8C00" alt="Protocol: Modbus TCP"></a>
  <a href="https://github.com/malgaroshy-maker/factoryforge"><img src="https://img.shields.io/badge/FactoryForge-1.1.1-003366" alt="FactoryForge 1.1.1"></a>
</p>

CODESYS V3.5 Structured Text (ST) PLC program for monitoring and controlling a simulated water tank over Modbus TCP.

> The companion Windows SCADA/HMI client is available in [ricky-kiva/scada-hmi-water-tank](https://github.com/ricky-kiva/scada-hmi-water-tank).

## Features

- **State machine control** — `STOPPED`, `RUNNING`, and `FAULT` states with rising-edge start, valve gating (`0.0%` when not `RUNNING`), and `FAULT` → `STOPPED` auto-clear requiring a fresh start edge.
- **Tank & rate-of-change monitoring** — clamps tank level (`0.0–100.0%`), filters non-finite values, and computes rate of change (`%/s`) every `500 ms`.
- **Alarms & beacon outputs** — configurable high-level threshold (`80.0%` default), seized-valve `TankFault` detection, `AlarmCode` bitmask, and FactoryForge `AlarmBeacon` (`beacon` and `horn`) control.
- **Dual Modbus TCP communication** — `ModbusFB.ClientTCP` polls/writes `factoryforge-sidecar` (`127.0.0.1:5502`), while `ModbusFB.ServerTCP` serves SCADA (`127.0.0.1:502`, Unit ID `1`) with separated `0x`/`1x`/`3x`/`4x` areas and Big-Endian `FLOAT32` (`ABCD`) encoding.
- **Cyclic execution & heartbeat** — `20 ms` `MainTask` cycle with a `500 ms` `PlcHeartbeat` counter.

## Screenshots

### Normal Operation

![Normal tank level monitoring](docs/assets/readme-ss-no-alarm-1-1-c.jpg)

### High-Level Alarm Active

![High-level alarm active](docs/assets/readme-ss-alarm-1-1-c.jpg)

### FactoryForge 3D Simulation

![FactoryForge 3D tank simulation](docs/assets/readme-ss-sim-1-1-c.jpg)

## Prerequisites

- **OS:** Windows 10 or 11 (`x64`).
- **PLC IDE & runtime:** [CODESYS V3.5](https://www.codesys.com/) (`CODESYS Control Win V3`, `ModbusFB 4.5.0.0`).
- **3D simulation:** [FactoryForge v1.1.1](https://github.com/malgaroshy-maker/factoryforge) (with `factoryforge-sidecar`).
- **SCADA client (Optional):** [Simple SCADA & HMI Water Tank](https://github.com/ricky-kiva/scada-hmi-water-tank).

## FactoryForge Simulation File

The project includes a FactoryForge 3D water tank simulation.

- **Scene:** [`simulation/tank_level_monitoring.json`](simulation/tank_level_monitoring.json)
- **Scene components:** `LevelTank` and `AlarmBeacon`
- **Communication:** Modbus TCP through `factoryforge-sidecar` (`127.0.0.1:5502`)

See [Running with CODESYS & FactoryForge](#running-with-codesys--factoryforge) for setup instructions.

## Running with CODESYS & FactoryForge

### A. CODESYS

1. Open **CODESYS Control Win V3** (search from the Windows taskbar).
2. Open [`plc-water-tank.project`](plc-water-tank.project) in **CODESYS V3.5**.
3. Build: **Build → Generate Code** (`F11`).
4. Configure communication (if needed):
   - Select **Device** in the left **Devices** pane.
   - Open **Communication Settings** → **Scan Network**, select your PC name, and press **Enter** in the dropdown.
   - Confirm both **Gateway** and your PC show green indicators.
5. Log in: **Online → Login** (`Alt + F8`).
6. Start PLC: **Debug → Start** (`F5`).

### B. FactoryForge

1. Open **Command Prompt** or **PowerShell** and run (replace `your-factory-forge-directory` with your actual path):
   ```powershell
   your-factory-forge-directory\factoryforge-sidecar.exe connect --driver modbus-tcp -o host 127.0.0.1 -o port 5502
   ```
2. Open **FactoryForge**, click **Open Saved Scene**, and choose [`simulation/tank_level_monitoring.json`](simulation/tank_level_monitoring.json).
3. Confirm the top-right driver indicator is green and shows `tank-level-monitoring`.

### C. HMI (Optional)

Launch `ScadaHmiWaterTank.exe` from [ricky-kiva/scada-hmi-water-tank](https://github.com/ricky-kiva/scada-hmi-water-tank) (connects by default to `127.0.0.1:502`, Unit ID `1`). Without the HMI, you can inspect tags in FactoryForge or run the verification script below.

## Verification

With CODESYS and FactoryForge running, verify the Modbus TCP register contract using Python 3:

```powershell
python scripts/verify_modbus_e2e.py --skip-interactive
```

Omit `--skip-interactive` for the guided `TankFault` check, or run with `--auto-fault --sidecar-exe <path>` to test fault injection automatically. Simulation test POUs (`PRG_FloatHelperTests`, `PRG_ControlLogicTests`) are also included in `MainTask` for CODESYS simulation mode.

## Project Layout

| Path | Purpose |
|---|---|
| [`plc-water-tank.project`](plc-water-tank.project) | CODESYS V3.5 project file |
| [`plc-water-tank_src/`](plc-water-tank_src/) | Exported Structured Text sources (`PLC_PRG`, `FBs`, `Functions`, `GVLs`, `DUTs`, `Tests`) |
| [`simulation/tank_level_monitoring.json`](simulation/tank_level_monitoring.json) | FactoryForge 3D scene (`LevelTank` + `AlarmBeacon`) |
| [`scripts/verify_modbus_e2e.py`](scripts/verify_modbus_e2e.py) | Live Modbus TCP contract verification script |
| [`docs/contract/PLC_SCADA_Integration_Contract.md`](docs/contract/PLC_SCADA_Integration_Contract.md) | Frozen Modbus TCP register map (`0x`/`1x`/`3x`/`4x`) and state/alarm contract |

## Attribution

- **Developer:** [Rickyslash](https://rickyslash.my.id)
- **FactoryForge:** [Mahamed Algaroshy](https://github.com/malgaroshy-maker/factoryforge)

## License

GNU General Public License v3.0 — see [`LICENSE.txt`](LICENSE.txt).
