fbTankMonitor(
    rRawTankLevel := rRawSimLevel,
    xLevelValid   := xSimLevelValid
);
GVL_Process.rTankLevel := fbTankMonitor.rTankLevel;
GVL_Process.rLevelRateOfChange := fbTankMonitor.rLevelRateOfChange;

fbStateMachine(
    xMachineCommand := GVL_Process.xMachineCommand,
    xTankFault      := GVL_Process.xTankFault,
    rFillCommand    := GVL_Process.rFillCommand,
    rDrainCommand   := GVL_Process.rDrainCommand
);
GVL_Process.eMachineState := fbStateMachine.eState;
GVL_Process.rActualFillOutput := fbStateMachine.rActualFillOutput;
GVL_Process.rActualDrainOutput := fbStateMachine.rActualDrainOutput;

fbAlarmManager(
    rTankLevel      := GVL_Process.rTankLevel,
    rAlarmThreshold := GVL_Process.rAlarmThreshold,
    xTankFault      := GVL_Process.xTankFault
);
GVL_Process.xHighLevelAlarm := fbAlarmManager.xHighLevelAlarm;
GVL_Process.xAlarmActive := fbAlarmManager.xAlarmActive;
GVL_Process.nAlarmCode := fbAlarmManager.nAlarmCode;
GVL_Process.xBeaconOn := fbAlarmManager.xBeaconOn;
GVL_Process.xHornOn := fbAlarmManager.xHornOn;

tonHeartbeat(IN := TRUE, PT := T#500MS);
IF tonHeartbeat.Q THEN
    GVL_Process.nPlcHeartbeat := GVL_Process.nPlcHeartbeat + 1;
    tonHeartbeat(IN := FALSE, PT := T#500MS);
END_IF
