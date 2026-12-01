(* Unpacks two Big-Endian ABCD UINT registers and clamps valid values to [0.0, 100.0] %. *)
FUNCTION F_UnpackPercentReg : REAL
VAR_INPUT
    nMsw      : UINT;
    nLsw      : UINT;
    rFallback : REAL := 0.0;
END_VAR
VAR_OUTPUT
    xValid : BOOL;
END_VAR
VAR
    rUnpacked : REAL;
END_VAR

rUnpacked := F_WordsToReal(
    wMsw      := UINT_TO_WORD(nMsw),
    wLsw      := UINT_TO_WORD(nLsw),
    rFallback := rFallback,
    xValid    => xValid
);

IF xValid THEN
    F_UnpackPercentReg := F_ClampReal(
        rValue := rUnpacked,
        rMin   := GVL_Process.c_rPercentMin,
        rMax   := GVL_Process.c_rPercentMax
    );
ELSE
    F_UnpackPercentReg := rFallback;
END_IF
