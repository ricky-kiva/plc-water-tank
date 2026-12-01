"""Live Modbus TCP end-to-end verification client for plc-water-tank.

Tests docs/contract/PLC_SCADA_Integration_Contract.md against a running
CODESYS Control Win V3 PLC on 127.0.0.1:502 connected to FactoryForge via
factoryforge-sidecar on 127.0.0.1:5502.
"""

from __future__ import annotations

import argparse
import base64
import json
import math
import os
import socket
import struct
import subprocess
import sys
import time
from typing import Sequence


class ModbusError(RuntimeError):
    """Raised on Modbus protocol, socket, or exception errors."""


class ModbusTcpClient:
    """Minimal dependency-free Modbus TCP client (FC 01, 02, 03, 04, 05, 16)."""

    def __init__(self, host: str = "127.0.0.1", port: int = 502, unit_id: int = 1, timeout: float = 2.0) -> None:
        self.host = host
        self.port = port
        self.unit_id = unit_id
        self.timeout = timeout
        self._tx_id = 0
        self._sock: socket.socket | None = None

    def connect(self) -> None:
        self.close()
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(self.timeout)
        sock.connect((self.host, self.port))
        self._sock = sock

    def close(self) -> None:
        if self._sock is not None:
            try:
                self._sock.close()
            finally:
                self._sock = None

    def _recv_exact(self, n: int) -> bytes:
        assert self._sock is not None
        chunks = bytearray()
        while len(chunks) < n:
            part = self._sock.recv(n - len(chunks))
            if not part:
                raise ModbusError("Socket closed by peer")
            chunks.extend(part)
        return bytes(chunks)

    def _transact(self, fc: int, payload: bytes) -> bytes:
        if self._sock is None:
            raise ModbusError("Not connected")
        self._tx_id = (self._tx_id + 1) & 0xFFFF
        pdu = struct.pack(">B", fc) + payload
        mbap = struct.pack(">HHHB", self._tx_id, 0, len(pdu) + 1, self.unit_id)
        self._sock.sendall(mbap + pdu)

        header = self._recv_exact(7)
        rx_tx, proto, length, rx_unit = struct.unpack(">HHHB", header)
        if rx_tx != self._tx_id or proto != 0 or rx_unit != self.unit_id:
            raise ModbusError(f"Unexpected MBAP header: tx={rx_tx}, proto={proto}, unit={rx_unit}")
        body = self._recv_exact(length - 1)
        rx_fc = body[0]
        if rx_fc == (fc | 0x80):
            raise ModbusError(f"Modbus exception fc=0x{fc:02X} code=0x{body[1]:02X}")
        if rx_fc != fc:
            raise ModbusError(f"Unexpected function code 0x{rx_fc:02X} (expected 0x{fc:02X})")
        return body[1:]

    @staticmethod
    def _unpack_bits(data: bytes, count: int) -> list[bool]:
        byte_count = data[0]
        raw = data[1 : 1 + byte_count]
        return [bool((raw[i // 8] >> (i % 8)) & 1) for i in range(count)]

    def read_coils(self, addr: int, count: int) -> list[bool]:
        return self._unpack_bits(self._transact(0x01, struct.pack(">HH", addr, count)), count)

    def read_discrete_inputs(self, addr: int, count: int) -> list[bool]:
        return self._unpack_bits(self._transact(0x02, struct.pack(">HH", addr, count)), count)

    def read_holding_registers(self, addr: int, count: int) -> list[int]:
        data = self._transact(0x03, struct.pack(">HH", addr, count))
        byte_count = data[0]
        return list(struct.unpack(f">{count}H", data[1 : 1 + byte_count]))

    def read_input_registers(self, addr: int, count: int) -> list[int]:
        data = self._transact(0x04, struct.pack(">HH", addr, count))
        byte_count = data[0]
        return list(struct.unpack(f">{count}H", data[1 : 1 + byte_count]))

    def write_single_coil(self, addr: int, value: bool) -> None:
        self._transact(0x05, struct.pack(">HH", addr, 0xFF00 if value else 0x0000))

    def write_multiple_registers(self, addr: int, values: Sequence[int]) -> None:
        payload = struct.pack(f">HHB{len(values)}H", addr, len(values), len(values) * 2, *values)
        self._transact(0x10, payload)


def regs_to_float(msw: int, lsw: int) -> float:
    return struct.unpack(">f", struct.pack(">HH", msw, lsw))[0]


def float_to_regs(value: float) -> tuple[int, int]:
    return struct.unpack(">HH", struct.pack(">f", value))


def read_snapshot(client: ModbusTcpClient) -> dict:
    di = client.read_discrete_inputs(0, 4)
    ir = client.read_input_registers(0, 11)
    coil = client.read_coils(0, 1)
    hr = client.read_holding_registers(0, 6)
    return {
        "TankFault": di[0],
        "HighLevelAlarm": di[1],
        "AlarmActive": di[2],
        "SimCommsOk": di[3],
        "TankLevel": regs_to_float(ir[0], ir[1]),
        "RateOfChange": regs_to_float(ir[2], ir[3]),
        "ActualFillOutput": regs_to_float(ir[4], ir[5]),
        "ActualDrainOutput": regs_to_float(ir[6], ir[7]),
        "MachineState": ir[8],
        "AlarmCode": ir[9],
        "PlcHeartbeat": ir[10],
        "MachineCommand": coil[0],
        "FillCommand": regs_to_float(hr[0], hr[1]),
        "DrainCommand": regs_to_float(hr[2], hr[3]),
        "AlarmThreshold": regs_to_float(hr[4], hr[5]),
    }


def wait_until(predicate, timeout: float = 15.0, interval: float = 0.2, desc: str = "condition") -> dict:
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        last = predicate()
        if last[0]:
            return last[1]
        time.sleep(interval)
    raise AssertionError(f"Timed out waiting for {desc}; last snapshot={last[1] if last else None}")


def _ws_tagbus_force(tag: str, force_value: bool | None, host: str = "127.0.0.1", port: int = 7411) -> None:
    """Force or clear a tag directly on FactoryForge's tag bus when no sidecar is connected."""
    sock = socket.create_connection((host, port), timeout=3.0)
    try:
        key = base64.b64encode(os.urandom(16)).decode()
        req = (
            f"GET /tagbus HTTP/1.1\r\n"
            f"Host: {host}:{port}\r\n"
            f"Upgrade: websocket\r\n"
            f"Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            f"Sec-WebSocket-Version: 13\r\n\r\n"
        )
        sock.sendall(req.encode())
        buf = b""
        while b"\r\n\r\n" not in buf:
            buf += sock.recv(4096)

        def recv_json() -> dict:
            hdr = sock.recv(2)
            ln = hdr[1] & 0x7F
            if ln == 126:
                ln = struct.unpack(">H", sock.recv(2))[0]
            elif ln == 127:
                ln = struct.unpack(">Q", sock.recv(8))[0]
            data = b""
            while len(data) < ln:
                data += sock.recv(ln - len(data))
            return json.loads(data.decode())

        def send_json(obj: dict) -> None:
            payload = json.dumps(obj).encode()
            mask = os.urandom(4)
            hdr = bytearray([0x81])
            if len(payload) < 126:
                hdr.append(0x80 | len(payload))
            else:
                hdr.append(0x80 | 126)
                hdr.extend(struct.pack(">H", len(payload)))
            hdr.extend(mask)
            masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            sock.sendall(bytes(hdr) + masked)

        _hello = recv_json()
        desc = recv_json()
        epoch = desc["epoch"]
        if force_value is None:
            send_json({"t": "force", "epoch": epoch, "clear": [tag]})
        else:
            send_json({"t": "force", "epoch": epoch, "values": {tag: force_value}})
        time.sleep(0.15)
    finally:
        sock.close()


def _kill_sidecars() -> None:
    subprocess.run(
        ["taskkill", "/F", "/IM", "factoryforge-sidecar.exe"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )


def _start_sidecar(sidecar_exe: str, sim_port: int) -> subprocess.Popen:
    return subprocess.Popen(
        [sidecar_exe, "connect", "--driver", "modbus-tcp", "-o", "host", "127.0.0.1", "-o", "port", str(sim_port)],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )


def run_verification(
    host: str,
    port: int,
    unit_id: int,
    skip_interactive: bool,
    auto_fault: bool,
    sidecar_exe: str,
    sim_port: int,
) -> None:
    client = ModbusTcpClient(host=host, port=port, unit_id=unit_id)
    client.connect()
    try:
        # 1. Boot / baseline & Heartbeat
        print("[1/7] Checking SimCommsOk and PlcHeartbeat...")
        s0 = wait_until(
            lambda: ((s := read_snapshot(client))["SimCommsOk"], s),
            timeout=10.0,
            desc="SimCommsOk = TRUE",
        )
        assert s0["MachineState"] in (0, 2), f"Unexpected initial MachineState: {s0}"
        hb0 = s0["PlcHeartbeat"]
        time.sleep(1.2)
        s1 = read_snapshot(client)
        assert s1["PlcHeartbeat"] != hb0, f"PlcHeartbeat did not increment ({hb0} -> {s1['PlcHeartbeat']})"
        print(f"      PASS: SimCommsOk=True, Heartbeat {hb0} -> {s1['PlcHeartbeat']}")

        # Ensure clean stopped baseline and explicit AlarmThreshold = 80.0%
        client.write_single_coil(0, False)
        client.write_multiple_registers(0, float_to_regs(0.0))
        client.write_multiple_registers(2, float_to_regs(0.0))
        client.write_multiple_registers(4, float_to_regs(80.0))
        time.sleep(0.25)

        # 2. Start & Fill (60%)
        print("[2/7] Testing Start + FillCommand = 60%...")
        client.write_multiple_registers(0, float_to_regs(60.0))
        client.write_single_coil(0, True)
        snap = wait_until(
            lambda: (
                (s := read_snapshot(client))["MachineState"] == 1
                and abs(s["ActualFillOutput"] - 60.0) < 0.01
                and s["RateOfChange"] > 0.5,
                s,
            ),
            timeout=10.0,
            desc="RUNNING fill with positive RateOfChange",
        )
        print(f"      PASS: State={snap['MachineState']}, Level={snap['TankLevel']:.2f}%, RoC={snap['RateOfChange']:.2f}%/s")

        # 3. High-Level Alarm
        print("[3/7] Testing HighLevelAlarm (lowering threshold below TankLevel or filling past 80%)...")
        low_thresh = max(5.0, min(80.0, snap["TankLevel"] - 1.0)) if snap["TankLevel"] >= 6.0 else 5.0
        if snap["TankLevel"] < 80.0:
            client.write_multiple_registers(4, float_to_regs(low_thresh))
        snap = wait_until(
            lambda: (
                (s := read_snapshot(client))["HighLevelAlarm"]
                and s["AlarmActive"]
                and s["AlarmCode"] == 1,
                s,
            ),
            timeout=15.0,
            desc="HighLevelAlarm active (AlarmCode=1)",
        )
        time.sleep(1.2)
        print(f"      PASS: Level={snap['TankLevel']:.2f}% >= {snap['AlarmThreshold']:.1f}%, AlarmCode={snap['AlarmCode']}")

        # 4. Drain (100%) & Stop
        print("[4/7] Testing DrainCommand = 100%, Fill OFF, and Stop...")
        client.write_multiple_registers(0, float_to_regs(0.0))
        client.write_multiple_registers(2, float_to_regs(100.0))
        client.write_multiple_registers(4, float_to_regs(80.0))
        snap = wait_until(
            lambda: (
                (s := read_snapshot(client))["ActualDrainOutput"] > 99.0
                and s["RateOfChange"] < -0.5,
                s,
            ),
            timeout=10.0,
            desc="draining with negative RateOfChange",
        )
        client.write_single_coil(0, False)
        snap_stop = wait_until(
            lambda: (
                (s := read_snapshot(client))["MachineState"] == 0
                and s["ActualFillOutput"] == 0.0
                and s["ActualDrainOutput"] == 0.0,
                s,
            ),
            timeout=5.0,
            desc="STOPPED with zero valve outputs",
        )
        print(f"      PASS: Drain RoC={snap['RateOfChange']:.2f}%/s, Stopped State={snap_stop['MachineState']}")

        # 5. Clamping & NaN Guard + 0.0% Threshold after sync
        print("[5/7] Testing out-of-range clamping, NaN rejection, and 0.0% synced threshold...")
        client.write_multiple_registers(0, float_to_regs(150.0))
        client.write_multiple_registers(2, float_to_regs(-10.0))
        client.write_single_coil(0, True)
        wait_until(
            lambda: (
                (s := read_snapshot(client))["MachineState"] == 1
                and abs(s["ActualFillOutput"] - 100.0) < 0.01
                and abs(s["ActualDrainOutput"]) < 0.01,
                s,
            ),
            timeout=5.0,
            desc="clamped outputs 100% / 0%",
        )
        client.write_multiple_registers(0, (0x7FC0, 0x0000))
        client.write_multiple_registers(4, (0x7FC0, 0x0000))
        time.sleep(0.25)
        snap_nan = read_snapshot(client)
        assert not math.isnan(snap_nan["ActualFillOutput"]) and snap_nan["ActualFillOutput"] == 0.0, snap_nan
        assert abs(snap_nan["AlarmThreshold"] - 80.0) < 0.01, snap_nan
        client.write_multiple_registers(4, float_to_regs(0.0))
        time.sleep(0.25)
        snap_zero = read_snapshot(client)
        assert snap_zero["HighLevelAlarm"] and snap_zero["AlarmActive"], snap_zero
        client.write_multiple_registers(4, float_to_regs(80.0))
        client.write_single_coil(0, False)
        print("      PASS: Clamping, NaN rejection, and synced 0.0% threshold verified")

        # 6. SCADA Disconnect / Reconnect resilience
        print("[6/7] Testing SCADA disconnect / reconnect state retention...")
        client.write_multiple_registers(0, float_to_regs(45.0))
        client.write_single_coil(0, True)
        time.sleep(0.25)
        client.close()
        time.sleep(1.0)
        client.connect()
        snap_reconn = read_snapshot(client)
        assert snap_reconn["MachineState"] == 1, snap_reconn
        assert abs(snap_reconn["FillCommand"] - 45.0) < 0.01, snap_reconn
        assert abs(snap_reconn["AlarmThreshold"] - 80.0) < 0.01, snap_reconn
        client.write_single_coil(0, False)
        client.write_multiple_registers(0, float_to_regs(0.0))
        print("      PASS: State and holding registers retained across reconnect")

        # 7. Seized-Valve Fault, SimCommsOk drop/recovery & Recovery
        if auto_fault:
            print("[7/7] Testing SimCommsOk drop/recovery and FactoryForge TankFault -> FAULT -> STOPPED...")
            client.write_multiple_registers(0, float_to_regs(50.0))
            client.write_single_coil(0, True)
            wait_until(lambda: ((s := read_snapshot(client))["MachineState"] == 1, s), desc="RUNNING before fault")

            # Stop sidecar -> verify SimCommsOk drops FALSE -> force tank.fault=True -> restart sidecar
            _kill_sidecars()
            wait_until(lambda: (not (s := read_snapshot(client))["SimCommsOk"], s), timeout=10.0, desc="SimCommsOk = FALSE")
            _ws_tagbus_force("tank.fault", True)
            sc_proc = _start_sidecar(sidecar_exe, sim_port)
            try:
                snap_fault = wait_until(
                    lambda: (
                        (s := read_snapshot(client))["SimCommsOk"]
                        and s["TankFault"]
                        and s["MachineState"] == 2
                        and s["ActualFillOutput"] == 0.0
                        and s["ActualDrainOutput"] == 0.0
                        and (s["AlarmCode"] & 0x02) == 0x02,
                        s,
                    ),
                    timeout=12.0,
                    desc="SimCommsOk=True and FAULT state with zeroed outputs",
                )
                print(
                    f"      Observed FAULT: SimCommsOk={snap_fault['SimCommsOk']}, "
                    f"State={snap_fault['MachineState']}, AlarmCode={snap_fault['AlarmCode']}"
                )
            finally:
                sc_proc.terminate()
                _kill_sidecars()

            # Clear tank.fault while Coil 0 stays TRUE -> restart sidecar -> must enter STOPPED (0), not RUNNING
            _ws_tagbus_force("tank.fault", None)
            sc_proc2 = _start_sidecar(sidecar_exe, sim_port)
            try:
                snap_clear = wait_until(
                    lambda: (
                        (s := read_snapshot(client))["SimCommsOk"]
                        and not s["TankFault"]
                        and s["MachineState"] == 0,
                        s,
                    ),
                    timeout=12.0,
                    desc="auto-clear FAULT -> STOPPED (not RUNNING)",
                )
                assert snap_clear["MachineCommand"] is True and snap_clear["MachineState"] == 0, snap_clear
                client.write_single_coil(0, False)
                time.sleep(0.15)
                client.write_single_coil(0, True)
                snap_restart = wait_until(
                    lambda: ((s := read_snapshot(client))["MachineState"] == 1, s),
                    timeout=5.0,
                    desc="fresh rising edge restart",
                )
                client.write_single_coil(0, False)
                client.write_multiple_registers(0, float_to_regs(0.0))
                print(f"      PASS: SimCommsOk recovered, fault cleared to STOPPED, restarted on fresh edge (State={snap_restart['MachineState']})")
            finally:
                sc_proc2.terminate()
                _kill_sidecars()
        elif skip_interactive:
            print("[7/7] SKIPPED interactive TankFault test (--skip-interactive)")
        else:
            print("[7/7] Interactive TankFault test:")
            client.write_multiple_registers(0, float_to_regs(50.0))
            client.write_single_coil(0, True)
            wait_until(lambda: ((s := read_snapshot(client))["MachineState"] == 1, s), desc="RUNNING before fault")
            input("      -> Trigger tank.fault in FactoryForge (Fault tool), then press Enter...")
            snap_fault = wait_until(
                lambda: (
                    (s := read_snapshot(client))["TankFault"]
                    and s["MachineState"] == 2
                    and s["ActualFillOutput"] == 0.0
                    and s["ActualDrainOutput"] == 0.0
                    and (s["AlarmCode"] & 0x02) == 0x02,
                    s,
                ),
                timeout=10.0,
                desc="FAULT state with zeroed outputs",
            )
            print(f"      Observed FAULT: State={snap_fault['MachineState']}, AlarmCode={snap_fault['AlarmCode']}")
            input("      -> Clear tank.fault in FactoryForge (while Coil 0 stays TRUE), then press Enter...")
            snap_clear = wait_until(
                lambda: (not (s := read_snapshot(client))["TankFault"] and s["MachineState"] == 0, s),
                timeout=10.0,
                desc="auto-clear FAULT -> STOPPED (not RUNNING)",
            )
            assert snap_clear["MachineCommand"] is True and snap_clear["MachineState"] == 0, snap_clear
            client.write_single_coil(0, False)
            time.sleep(0.15)
            client.write_single_coil(0, True)
            snap_restart = wait_until(
                lambda: ((s := read_snapshot(client))["MachineState"] == 1, s),
                timeout=5.0,
                desc="fresh rising edge restart",
            )
            client.write_single_coil(0, False)
            client.write_multiple_registers(0, float_to_regs(0.0))
            print(f"      PASS: Fault cleared to STOPPED and restarted on fresh edge (State={snap_restart['MachineState']})")

        print("\nALL LIVE VERIFICATION CHECKS PASSED.")
    finally:
        client.close()


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify plc-water-tank live Modbus TCP contract")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=502)
    parser.add_argument("--unit-id", type=int, default=1)
    parser.add_argument("--skip-interactive", action="store_true")
    parser.add_argument("--auto-fault", action="store_true")
    parser.add_argument("--sidecar-exe", default=r"E:\Programs\FactoryForge\factoryforge-sidecar.exe")
    parser.add_argument("--sim-port", type=int, default=5502)
    args = parser.parse_args()
    try:
        run_verification(
            args.host,
            args.port,
            args.unit_id,
            args.skip_interactive,
            args.auto_fault,
            args.sidecar_exe,
            args.sim_port,
        )
        return 0
    except Exception as exc:
        print(f"\nVERIFICATION FAILED: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
