(* Evaluates High-Level Alarm, Tank Fault, AlarmCode bitmask, and AlarmBeacon outputs. *)
FUNCTION_BLOCK FB_AlarmManager
VAR_INPUT
    rTankLevel      : REAL := 0.0;
    rAlarmThreshold : REAL := GVL_Process.c_rDefaultAlarmThreshold;
    xTankFault      : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    xHighLevelAlarm : BOOL := FALSE;
    xAlarmActive    : BOOL := FALSE;
    nAlarmCode      : UINT := 0;
    xBeaconOn       : BOOL := FALSE;
    xHornOn         : BOOL := FALSE;
END_VAR
VAR
    rSafeThreshold : REAL;
END_VAR

rSafeThreshold := F_ClampReal(
    rValue := rAlarmThreshold,
    rMin   := GVL_Process.c_rPercentMin,
    rMax   := GVL_Process.c_rPercentMax
);

xHighLevelAlarm := (rTankLevel >= rSafeThreshold);
xAlarmActive := xHighLevelAlarm OR xTankFault;

nAlarmCode := 0;
IF xHighLevelAlarm THEN
    nAlarmCode := nAlarmCode OR 16#0001;
END_IF
IF xTankFault THEN
    nAlarmCode := nAlarmCode OR 16#0002;
END_IF

xBeaconOn := xAlarmActive;
xHornOn := xTankFault;
