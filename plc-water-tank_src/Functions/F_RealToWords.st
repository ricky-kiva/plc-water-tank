(* Splits an IEEE 754 REAL into Big-Endian ABCD words (wMsw = bits 31..16, wLsw = bits 15..0).
   Returns FALSE and zeros words if rValue is NaN or +-Infinity. *)
FUNCTION F_RealToWords : BOOL
VAR_INPUT
    rValue : REAL;
END_VAR
VAR_OUTPUT
    wMsw : WORD;
    wLsw : WORD;
END_VAR
VAR
    uConv : U_RealDword;
END_VAR

uConv.rValue := rValue;

// IEEE 754 single-precision exponent all-1s (bits 30..23) indicates NaN or +-Infinity.
IF (uConv.dwValue AND 16#7F800000) = 16#7F800000 THEN
    wMsw := 16#0000;
    wLsw := 16#0000;
    F_RealToWords := FALSE;
    RETURN;
END_IF

wMsw := DWORD_TO_WORD(SHR(uConv.dwValue, 16));
wLsw := DWORD_TO_WORD(uConv.dwValue AND 16#0000FFFF);
F_RealToWords := TRUE;
