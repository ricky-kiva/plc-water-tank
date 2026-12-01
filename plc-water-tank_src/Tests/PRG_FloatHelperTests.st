(* Test harness POU for Phase 1 float/clamp helpers and SCADA data model validation. *)
PROGRAM PRG_FloatHelperTests
VAR
    rPackIn       : REAL := 0.0;
    xPackUseNan   : BOOL := FALSE;
    wPackMsw      : WORD := 0;
    wPackLsw      : WORD := 0;
    xPackOk       : BOOL := FALSE;

    wUnpackMsw    : WORD := 0;
    wUnpackLsw    : WORD := 0;
    rFallback     : REAL := 0.0;
    rUnpackOut    : REAL := 0.0;
    xUnpackValid  : BOOL := FALSE;

    rClampIn      : REAL := 0.0;
    rClampMin     : REAL := 0.0;
    rClampMax     : REAL := 100.0;
    rClampOut     : REAL := 0.0;

    xTestServer   : BOOL := FALSE;
    uiTestPort    : UINT := 15503;
    fbTestServer  : FB_ScadaModbusServer;
    xServerOk     : BOOL := FALSE;
    xServerErr    : BOOL := FALSE;
    uNanConv      : U_RealDword;
END_VAR

IF xPackUseNan THEN
    uNanConv.dwValue := 16#7FC00000;
    xPackOk := F_RealToWords(
        rValue := uNanConv.rValue,
        wMsw   => wPackMsw,
        wLsw   => wPackLsw
    );
ELSE
    xPackOk := F_RealToWords(
        rValue := rPackIn,
        wMsw   => wPackMsw,
        wLsw   => wPackLsw
    );
END_IF

rUnpackOut := F_WordsToReal(
    wMsw      := wUnpackMsw,
    wLsw      := wUnpackLsw,
    rFallback := rFallback,
    xValid    => xUnpackValid
);

rClampOut := F_ClampReal(
    rValue := rClampIn,
    rMin   := rClampMin,
    rMax   := rClampMax
);

IF xTestServer THEN
    fbTestServer(xEnable := TRUE, uiPort := uiTestPort);
    xServerOk := fbTestServer.xRunning;
    xServerErr := fbTestServer.xError;
ELSE
    fbTestServer(xEnable := FALSE, uiPort := uiTestPort);
END_IF
