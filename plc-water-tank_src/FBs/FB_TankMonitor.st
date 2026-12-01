(* Validates/clamps tank level (0.0-100.0%) and computes rate of change (%/s) over a deterministic sample interval. *)
{attribute 'no_assign'}
FUNCTION_BLOCK FB_TankMonitor
VAR_INPUT
    rRawTankLevel  : REAL := 0.0;
    xLevelValid    : BOOL := TRUE;
    tSamplePeriod  : TIME := T#500MS;
    xReset         : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    rTankLevel         : REAL := 0.0;
    rLevelRateOfChange : REAL := 0.0;
END_VAR
VAR
    tonSample     : TON;
    xInitialized  : BOOL := FALSE;
    rPrevLevel    : REAL := 0.0;
    tLastSample   : TIME := T#0MS;
    tEffective    : TIME;
    tNow          : TIME;
    nElapsedMs    : UDINT;
    rDelta        : REAL;
    uLevelConv    : U_RealDword;
    xIsFinite     : BOOL;
END_VAR

uLevelConv.rValue := rRawTankLevel;
xIsFinite := (uLevelConv.dwValue AND 16#7F800000) <> 16#7F800000;

IF xLevelValid AND xIsFinite THEN
    rTankLevel := F_ClampReal(
        rValue := rRawTankLevel,
        rMin   := GVL_Process.c_rPercentMin,
        rMax   := GVL_Process.c_rPercentMax
    );
END_IF

IF tSamplePeriod < T#50MS THEN
    tEffective := T#50MS;
ELSE
    tEffective := tSamplePeriod;
END_IF

tNow := TIME();

IF xReset OR (NOT xInitialized) THEN
    xInitialized := TRUE;
    rPrevLevel := rTankLevel;
    tLastSample := tNow;
    rLevelRateOfChange := 0.0;
    tonSample(IN := FALSE, PT := tEffective);
    RETURN;
END_IF

tonSample(IN := TRUE, PT := tEffective);

IF tonSample.Q THEN
    nElapsedMs := TIME_TO_UDINT(tNow - tLastSample);
    IF nElapsedMs > 0 THEN
        rDelta := rTankLevel - rPrevLevel;
        IF ABS(rDelta) < 0.0001 THEN
            rLevelRateOfChange := 0.0;
        ELSE
            rLevelRateOfChange := rDelta / (UDINT_TO_REAL(nElapsedMs) / 1000.0);
        END_IF
    END_IF

    rPrevLevel := rTankLevel;
    tLastSample := tNow;
    tonSample(IN := FALSE, PT := tEffective);
END_IF
