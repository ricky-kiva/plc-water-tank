(* Reassembles Big-Endian ABCD words (wMsw = bits 31..16, wLsw = bits 15..0) into IEEE 754 REAL.
   Returns rFallback and sets xValid := FALSE if the bit pattern is NaN or +-Infinity. *)
FUNCTION F_WordsToReal : REAL
VAR_INPUT
    wMsw      : WORD;
    wLsw      : WORD;
    rFallback : REAL := 0.0;
END_VAR
VAR_OUTPUT
    xValid : BOOL;
END_VAR
VAR
    uConv : U_RealDword;
END_VAR

uConv.dwValue := SHL(WORD_TO_DWORD(wMsw), 16) OR WORD_TO_DWORD(wLsw);

// IEEE 754 single-precision exponent all-1s (bits 30..23) indicates NaN or +-Infinity.
IF (uConv.dwValue AND 16#7F800000) = 16#7F800000 THEN
    xValid := FALSE;
    F_WordsToReal := rFallback;
    RETURN;
END_IF

xValid := TRUE;
F_WordsToReal := uConv.rValue;
