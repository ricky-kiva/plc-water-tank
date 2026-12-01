(* Deterministic STOPPED / RUNNING / FAULT state machine with rising-edge Start and valve output gating. *)
{attribute 'no_assign'}
FUNCTION_BLOCK FB_MachineStateMachine
VAR_INPUT
    xMachineCommand : BOOL := FALSE;
    xTankFault      : BOOL := FALSE;
    rFillCommand    : REAL := 0.0;
    rDrainCommand   : REAL := 0.0;
END_VAR
VAR_OUTPUT
    eState             : E_MachineState := E_MachineState.STOPPED;
    rActualFillOutput  : REAL := 0.0;
    rActualDrainOutput : REAL := 0.0;
END_VAR
VAR
    rtrigStart : R_TRIG;
END_VAR

// Evaluate rising edge every scan so a command held TRUE across a fault cannot auto-start on recovery.
rtrigStart(CLK := xMachineCommand);

IF xTankFault THEN
    eState := E_MachineState.FAULT;
ELSE
    CASE eState OF
        E_MachineState.FAULT:
            eState := E_MachineState.STOPPED;

        E_MachineState.STOPPED:
            IF rtrigStart.Q THEN
                eState := E_MachineState.RUNNING;
            END_IF

        E_MachineState.RUNNING:
            IF NOT xMachineCommand THEN
                eState := E_MachineState.STOPPED;
            END_IF
    ELSE
        eState := E_MachineState.STOPPED;
    END_CASE
END_IF

IF eState = E_MachineState.RUNNING THEN
    rActualFillOutput := F_ClampReal(
        rValue := rFillCommand,
        rMin   := GVL_Process.c_rPercentMin,
        rMax   := GVL_Process.c_rPercentMax
    );
    rActualDrainOutput := F_ClampReal(
        rValue := rDrainCommand,
        rMin   := GVL_Process.c_rPercentMin,
        rMax   := GVL_Process.c_rPercentMax
    );
ELSE
    rActualFillOutput := 0.0;
    rActualDrainOutput := 0.0;
END_IF
