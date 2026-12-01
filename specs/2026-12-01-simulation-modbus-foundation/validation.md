# Validation Criteria: Phase 1 — Simulation Setup & Modbus I/O Foundation

**Plan:** [plan.md](plan.md) · **Requirements:** [requirements.md](requirements.md) · **Contract:** [PLC_SCADA_Integration_Contract.md](../../docs/contract/PLC_SCADA_Integration_Contract.md)

Phase 1 is complete and ready to merge into `main` when all checks below pass after the final edit.

---

## 1. FactoryForge & Sidecar Verification

- [ ] FactoryForge scene is saved in `simulation/` at project root and opens with `tank` (`LevelTank`, engineering mode `0.0–100.0 %`) and `beacon` (`AlarmBeacon`).
- [ ] `factoryforge-sidecar connect --driver modbus-tcp -o port 5502` prints and matches this exact register map:
  - Coils (`0x`): `0` = `beacon.beacon`, `1` = `beacon.horn`
  - Discrete Inputs (`1x`): `0` = `tank.fault`
  - Input Registers (`3x`): `0..1` = `tank.level`
  - Holding Registers (`4x`): `0..1` = `tank.drain`, `2..3` = `tank.fill`

## 2. CODESYS Build & Device Configuration

- [ ] `codesys` `compile` (`check_all: true, deep: true`) finishes with **0 errors**.
- [ ] `get_devices` confirms:
  - `Modbus_TCP_Client` → `FactoryForge_Sidecar` targets `127.0.0.1:5502` with all 6 FactoryForge tags mapped to `GVL_IO`.
  - `SCADA_Modbus_Server` listens on `127.0.0.1:502`, Unit ID `1`, with **Discrete Bit Areas** enabled and watchdog configured so polling gaps do not zero Holding Registers.
  - All SCADA contract points (`1x0–1x3`, `3x0–3x10`, `0x0`, `4x0–4x5`) are mapped to `GVL_IO`.
- [ ] `export_sources` exports updated ST sources cleanly for Git review.

## 3. Automated Simulation Tests (`codesys_sim_test`)

Run `codesys_sim_test` on the helper functions and confirm **100% pass**:

| Test Case | Input | Expected Output |
|---|---|---|
| Pack `80.0` (`ABCD`) | `F_RealToWords(80.0)` | `wMsw = 16#42A0`, `wLsw = 16#0000` |
| Unpack `80.0` (`ABCD`) | `F_WordsToReal(16#42A0, 16#0000, rFallback := 0.0)` | `80.0` (±`0.0001`), `xValid = TRUE` |
| Boundary `0.0` & `100.0` | `F_RealToWords` → `F_WordsToReal` | Exact round-trip (`0.0`, `100.0`), `xValid = TRUE` |
| Signed negative (`-12.5`) | `F_RealToWords(-12.5)` → `F_WordsToReal` | `-12.5` (±`0.0001`), `xValid = TRUE` |
| `NaN` rejection | `F_WordsToReal(16#7FC0, 16#0000, rFallback := 80.0)` | `80.0`, `xValid = FALSE` |
| `+Inf` / `-Inf` rejection | `F_WordsToReal(16#7F80, 16#0000, rFallback := 0.0)` and `16#FF80, 16#0000` | `0.0`, `xValid = FALSE` |
| Clamp range `[0.0, 100.0]` | `F_ClampReal(-5.0, 0.0, 100.0)`, `(50.0, ...)`, `(120.0, ...)` | `0.0`, `50.0`, `100.0` |

## 4. Git & Merge Gate

- [ ] All changes are on `feature/1-simulation-modbus-foundation` (no direct commits on `main`).
- [ ] [specs/roadmap.md](../roadmap.md) Phase 1 tasks and Checkpoint 1 are checked off.
- [ ] PR opened against `main`, linked to Issue `#1`, reviewed, and merged cleanly.
