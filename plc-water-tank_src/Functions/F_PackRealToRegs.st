(* Packs a finite REAL into two Big-Endian ABCD UINT Modbus registers via F_RealToWords. *)
FUNCTION F_PackRealToRegs : BOOL
VAR_INPUT
    rValue : REAL;
END_VAR
VAR_OUTPUT
    nMsw : UINT;
    nLsw : UINT;
END_VAR
VAR
    wMsw : WORD;
    wLsw : WORD;
END_VAR

F_PackRealToRegs := F_RealToWords(
    rValue := rValue,
    wMsw   => wMsw,
    wLsw   => wLsw
);
nMsw := WORD_TO_UINT(wMsw);
nLsw := WORD_TO_UINT(wLsw);
