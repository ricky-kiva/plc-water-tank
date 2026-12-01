(* Wraps ModbusFB.ServerTCP to serve SCADA requests with strictly separated 0x/1x/3x/4x tables. *)
{attribute 'no_assign'}
FUNCTION_BLOCK FB_ScadaModbusServer
VAR_INPUT
    xEnable : BOOL := TRUE;
    xReset  : BOOL := FALSE;
    uiPort  : UINT := GVL_IO.c_nScadaPort;
END_VAR
VAR_OUTPUT
    xRunning           : BOOL;
    xError             : BOOL;
    eErrorID           : ModbusFB.Error;
    uiConnectedClients : UINT;
    udiNumMsgRecv      : UDINT;
END_VAR
VAR
    fbServer : ModbusFB.ServerTCP;
END_VAR

fbServer(
    xEnable         := xEnable,
    xReset          := xReset,
    wsInterfaceName := "",
    uiPort          := uiPort,
    fcsSupported    := ModbusFB.Constants.SUPPORTED_FCS_SIMPLE_SERVER,
    dataModel       := GVL_IO.stScadaDataModel
);

xRunning           := fbServer.xRunning;
xError             := fbServer.xError;
eErrorID           := fbServer.eErrorID;
uiConnectedClients := fbServer.uiConnectedClients;
udiNumMsgRecv      := fbServer.udiNumMsgRecv;
