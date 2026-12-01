# Validation Criteria: Phase 1 — Simulation Setup & Modbus I/O Foundation

**Plan:** [plan.md](plan.md) · **Requirements:** [requirements.md](requirements.md) · **Contract:** [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)

Phase 1 is complete and ready to merge into `main` when all checks below pass after the final edit.

---

## 1. FactoryForge & Sidecar Verification

- [x] FactoryForge scene is saved in `simulation/` at project root and opens with `tank` (`LevelTank`, engineering mode `0.0–100.0 %`) and `beacon` (`AlarmBeacon`).
- [x] `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` prints and matches this exact register map:
  - Coils (`0x`): `0` = `beacon.beacon`, `1` = `beacon.horn`
  - Discrete Inputs (`1x`): `0` = `tank.fault`
  - Input Registers (`3x`): `0..1` = `tank.level`
  - Holding Registers (`4x`): `0..1` = `tank.drain`, `2..3` = `tank.fill`

## 2. CODESYS Build & Modbus Configuration

- [x] `codesys` `compile` (`check_all: true, deep: true`) finishes with **0 errors** and **0 warnings**.
- [x] `GVL_IO`, `FB_SimModbusClient`, and `FB_ScadaModbusServer` confirm:
  - `FB_SimModbusClient` targets `127.0.0.1:5502` with sequential FC02/FC04/FC15/FC16 requests for all 6 FactoryForge tags in `GVL_IO`.
  - `FB_ScadaModbusServer` listens on port `502` using `GVL_IO.stScadaDataModel` with strictly separated `0x`, `1x`, `3x`, and `4x` tables covering all SCADA contract points (`1x0–1x3`, `3x0–3x10`, `0x0`, `4x0–4x5`) and no watchdog zeroing.
- [x] `export_sources` exports updated ST sources cleanly to `plc-water-tank_src/` for Git review.

## 3. Automated Simulation Tests (`codesys_sim_test`)

Run `codesys_sim_test` on `Tests/PRG_FloatHelperTests` and confirm **100% pass** (`7 passed, 0 failed`):

| Test Case | Input | Expected Output |
|---|---|---|
| Pack `80.0` (`ABCD`) | `F_RealToWords(80.0)` | `wMsw = 16#42A0`, `wLsw = 16#0000`, `TRUE` |
| Unpack `80.0` (`ABCD`) | `F_WordsToReal(16#42A0, 16#0000, rFallback := 0.0)` | `80.0` (±`0.0001`), `xValid = TRUE` |
| Boundary `0.0` & `100.0` | `F_RealToWords` → `F_WordsToReal` | Exact round-trip (`0.0`, `100.0`), `xValid = TRUE` |
| Signed negative (`-12.5`) | `F_RealToWords(-12.5)` → `F_WordsToReal` | `-12.5` (±`0.0001`), `xValid = TRUE` |
| `NaN` / `±Inf` rejection | `F_WordsToReal` (`16#7FC0`, `16#7F80`, `16#FF80`) & `F_RealToWords(NaN)` | Fallback / `(0, 0)`, `xValid = FALSE` / `FALSE` |
| Clamp range `[0.0, 100.0]` | `F_ClampReal(-5.0, 0, 100)`, `(50.0, ...)`, `(120.0, ...)`, swapped bounds | `0.0`, `50.0`, `100.0`, `10.0` |
| SCADA `ServerTCP` data model | `FB_ScadaModbusServer(xEnable := TRUE, uiPort := 15503)` | `xRunning = TRUE`, `xError = FALSE` |

## 4. Git & Merge Gate

- [ ] All changes are on `feature/1-simulation-modbus-foundation` (no direct commits on `main`).
- [ ] [specs/roadmap.md](../roadmap.md) Phase 1 tasks and Checkpoint 1 are checked off.
- [ ] PR opened against `main`, linked to Issue `#1`, reviewed, and merged cleanly.
