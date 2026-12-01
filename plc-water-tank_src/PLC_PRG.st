(* Main cyclic PLC program delegating I/O acquisition, control, and output mapping to Actions. *)
PROGRAM PLC_PRG
VAR
    xEnableComms   : BOOL := TRUE;
    fbSimClient    : FB_SimModbusClient;
    fbScadaServer  : FB_ScadaModbusServer;
    fbTankMonitor  : FB_TankMonitor;
    fbStateMachine : FB_MachineStateMachine;
    fbAlarmManager : FB_AlarmManager;
    tonHeartbeat   : TON;

    rRawSimLevel   : REAL := 0.0;
    xSimLevelValid : BOOL := FALSE;
    xCmdValid      : BOOL := FALSE;
    xThreshValid   : BOOL := FALSE;
END_VAR

A_ReadInputs();
A_ProcessControl();
A_WriteOutputs();
