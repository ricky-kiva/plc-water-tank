(* Simulation test harness POU for Phase 2 control, alarm, and state machine logic. *)
PROGRAM PRG_ControlLogicTests
VAR
    // Task Group 1: FB_TankMonitor & FB_AlarmManager
    rRawLevel       : REAL := 0.0;
    rRampPerScan    : REAL := 0.0;
    xLevelValid     : BOOL := TRUE;
    tMonitorPeriod  : TIME := T#500MS;
    xMonitorReset   : BOOL := FALSE;
    fbTankMonitor   : FB_TankMonitor;

    rAlarmLevel     : REAL := 0.0;
    rAlarmThresh    : REAL := 80.0;
    xAlarmFault     : BOOL := FALSE;
    fbAlarmManager  : FB_AlarmManager;

    // Task Group 2: FB_MachineStateMachine unit harness
    xSmCommand      : BOOL := FALSE;
    xSmFault        : BOOL := FALSE;
    rSmFillCmd      : REAL := 0.0;
    rSmDrainCmd     : REAL := 0.0;
    fbStateMachine  : FB_MachineStateMachine;
END_VAR

IF rRampPerScan <> 0.0 THEN
    rRawLevel := rRawLevel + rRampPerScan;
END_IF

fbTankMonitor(
    rRawTankLevel := rRawLevel,
    xLevelValid   := xLevelValid,
    tSamplePeriod := tMonitorPeriod,
    xReset        := xMonitorReset
);

fbAlarmManager(
    rTankLevel      := rAlarmLevel,
    rAlarmThreshold := rAlarmThresh,
    xTankFault      := xAlarmFault
);

fbStateMachine(
    xMachineCommand := xSmCommand,
    xTankFault      := xSmFault,
    rFillCommand    := rSmFillCmd,
    rDrainCommand   := rSmDrainCmd
);
