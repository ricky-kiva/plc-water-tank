(* Polls and writes FactoryForge Sidecar (127.0.0.1:5502) sequentially via ModbusFB.ClientTCP.
   Runs one request at a time in a 4-step cycle to prevent ModbusFB client request starvation. *)
{attribute 'no_assign'}
FUNCTION_BLOCK FB_SimModbusClient
VAR_INPUT
    xEnable  : BOOL := TRUE;
    aIpAddr  : ARRAY [0..3] OF BYTE := GVL_IO.c_aSimIpAddr;
    uiPort   : UINT := GVL_IO.c_nSimPort;
    uiUnitId : UINT := GVL_IO.c_nSimUnitId;
END_VAR
VAR_OUTPUT
    xConnected : BOOL;
    xCommsOk   : BOOL;
    xError     : BOOL;
    eErrorID   : ModbusFB.Error;
END_VAR
VAR
    fbClient       : ModbusFB.ClientTCP;
    fbReadDi       : ModbusFB.ClientRequestReadDiscreteInputs;
    fbReadIr       : ModbusFB.ClientRequestReadInputRegisters;
    fbWriteCoils   : ModbusFB.ClientRequestWriteMultipleCoils;
    fbWriteHr      : ModbusFB.ClientRequestWriteMultipleRegisters;
    tonReconnect   : TON;
    nStep          : UINT := 0;
    xStepActive    : BOOL := FALSE;
    xCycleHadError : BOOL := FALSE;
    nConsecErrors  : UINT := 0;
    xReqDone       : BOOL := FALSE;
    xReqError      : BOOL := FALSE;
    eReqErr        : ModbusFB.Error;
END_VAR

// Auto-retry connection after 1s if ClientTCP enters an error state while enabled.
tonReconnect(IN := xEnable AND fbClient.xError, PT := T#1S);

fbClient(
    xConnect         := xEnable AND NOT tonReconnect.Q,
    aIPaddr          := aIpAddr,
    uiPort           := uiPort,
    tConnnectTimeOut := T#2S
);

xConnected := fbClient.xConnected;

IF (NOT xEnable) OR (NOT fbClient.xConnected) THEN
    xStepActive := FALSE;
    nStep := 0;
    xCycleHadError := FALSE;
    xCommsOk := FALSE;
    xError := fbClient.xError;
    eErrorID := fbClient.eErrorID;
ELSIF NOT xStepActive THEN
    xStepActive := TRUE;
END_IF

fbReadDi(
    xExecute        := xStepActive AND (nStep = 0),
    udiTimeOut      := 500000,
    rClient         := fbClient,
    uiUnitId        := uiUnitId,
    udiReplyTimeout := 250000,
    uiStartItem     := 0,
    uiQuantity      := 1,
    pData           := ADR(GVL_IO.axSimDiscreteInputs[0])
);

fbReadIr(
    xExecute        := xStepActive AND (nStep = 1),
    udiTimeOut      := 500000,
    rClient         := fbClient,
    uiUnitId        := uiUnitId,
    udiReplyTimeout := 250000,
    uiStartItem     := 0,
    uiQuantity      := 2,
    pData           := ADR(GVL_IO.anSimInputRegs[0])
);

fbWriteCoils(
    xExecute        := xStepActive AND (nStep = 2),
    udiTimeOut      := 500000,
    rClient         := fbClient,
    uiUnitId        := uiUnitId,
    udiReplyTimeout := 250000,
    uiStartItem     := 0,
    uiQuantity      := 2,
    pData           := ADR(GVL_IO.axSimCoils[0])
);

fbWriteHr(
    xExecute        := xStepActive AND (nStep = 3),
    udiTimeOut      := 500000,
    rClient         := fbClient,
    uiUnitId        := uiUnitId,
    udiReplyTimeout := 250000,
    uiStartItem     := 0,
    uiQuantity      := 4,
    pData           := ADR(GVL_IO.anSimHoldingRegs[0])
);

IF NOT (xStepActive AND fbClient.xConnected) THEN
    RETURN;
END_IF

CASE nStep OF
    0:
        xReqDone  := fbReadDi.xDone;
        xReqError := fbReadDi.xError;
        eReqErr   := fbReadDi.eErrorID;
    1:
        xReqDone  := fbReadIr.xDone;
        xReqError := fbReadIr.xError;
        eReqErr   := fbReadIr.eErrorID;
    2:
        xReqDone  := fbWriteCoils.xDone;
        xReqError := fbWriteCoils.xError;
        eReqErr   := fbWriteCoils.eErrorID;
    3:
        xReqDone  := fbWriteHr.xDone;
        xReqError := fbWriteHr.xError;
        eReqErr   := fbWriteHr.eErrorID;
END_CASE

IF xReqDone OR xReqError THEN
    xStepActive := FALSE;

    IF xReqError THEN
        xCycleHadError := TRUE;
        xError := TRUE;
        eErrorID := eReqErr;
        IF nConsecErrors < 65535 THEN
            nConsecErrors := nConsecErrors + 1;
        END_IF
        IF nConsecErrors >= 3 THEN
            xCommsOk := FALSE;
        END_IF
    END_IF

    nStep := (nStep + 1) MOD 4;
    IF nStep = 0 THEN
        IF NOT xCycleHadError THEN
            nConsecErrors := 0;
            xCommsOk := TRUE;
            xError := FALSE;
            eErrorID := ModbusFB.Error.OK;
        END_IF
        xCycleHadError := FALSE;
    END_IF
END_IF
