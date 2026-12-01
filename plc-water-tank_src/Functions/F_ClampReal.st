(* Clamps rValue into [rMin, rMax]; returns rMin if rValue is NaN or below rMin. *)
FUNCTION F_ClampReal : REAL
VAR_INPUT
    rValue : REAL;
    rMin   : REAL;
    rMax   : REAL;
END_VAR
VAR
    rLow  : REAL;
    rHigh : REAL;
END_VAR

IF rMin <= rMax THEN
    rLow := rMin;
    rHigh := rMax;
ELSE
    rLow := rMax;
    rHigh := rMin;
END_IF

IF (rValue >= rLow) AND (rValue <= rHigh) THEN
    F_ClampReal := rValue;
ELSIF rValue > rHigh THEN
    F_ClampReal := rHigh;
ELSE
    F_ClampReal := rLow;
END_IF
