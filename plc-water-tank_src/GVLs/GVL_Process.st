{attribute 'qualified_only'}
VAR_GLOBAL CONSTANT
    c_rDefaultAlarmThreshold : REAL := 80.0;
    c_rPercentMin            : REAL := 0.0;
    c_rPercentMax            : REAL := 100.0;
END_VAR

VAR_GLOBAL
    // Process inputs (acquired from FactoryForge simulation)
    rTankLevel         : REAL := 0.0;
    rLevelRateOfChange : REAL := 0.0;
    xTankFault         : BOOL := FALSE;
    xSimCommsOk        : BOOL := FALSE;

    // Operator commands & configuration (from SCADA)
    xMachineCommand    : BOOL := FALSE;
    rFillCommand       : REAL := 0.0;
    rDrainCommand      : REAL := 0.0;
    rAlarmThreshold    : REAL := c_rDefaultAlarmThreshold;
    xThresholdSynced   : BOOL := FALSE;

    // Control outputs, state & alarms (to simulation & SCADA)
    rActualFillOutput  : REAL := 0.0;
    rActualDrainOutput : REAL := 0.0;
    eMachineState      : E_MachineState := E_MachineState.STOPPED;
    xHighLevelAlarm    : BOOL := FALSE;
    xAlarmActive       : BOOL := FALSE;
    nAlarmCode         : UINT := 0;
    nPlcHeartbeat      : UINT := 0;
    xBeaconOn          : BOOL := FALSE;
    xHornOn            : BOOL := FALSE;
END_VAR
