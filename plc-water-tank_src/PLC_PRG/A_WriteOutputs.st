// FactoryForge simulation outputs
GVL_IO.axSimCoils[0] := GVL_Process.xBeaconOn;
GVL_IO.axSimCoils[1] := GVL_Process.xHornOn;
F_PackRealToRegs(
    rValue := GVL_Process.rActualDrainOutput,
    nMsw   => GVL_IO.anSimHoldingRegs[0],
    nLsw   => GVL_IO.anSimHoldingRegs[1]
);
F_PackRealToRegs(
    rValue := GVL_Process.rActualFillOutput,
    nMsw   => GVL_IO.anSimHoldingRegs[2],
    nLsw   => GVL_IO.anSimHoldingRegs[3]
);

// SCADA read-only discrete inputs & input registers
GVL_IO.axScadaDiscreteInputs[0] := GVL_Process.xTankFault;
GVL_IO.axScadaDiscreteInputs[1] := GVL_Process.xHighLevelAlarm;
GVL_IO.axScadaDiscreteInputs[2] := GVL_Process.xAlarmActive;
GVL_IO.axScadaDiscreteInputs[3] := GVL_Process.xSimCommsOk;

F_PackRealToRegs(
    rValue := GVL_Process.rTankLevel,
    nMsw   => GVL_IO.anScadaInputRegs[0],
    nLsw   => GVL_IO.anScadaInputRegs[1]
);
F_PackRealToRegs(
    rValue := GVL_Process.rLevelRateOfChange,
    nMsw   => GVL_IO.anScadaInputRegs[2],
    nLsw   => GVL_IO.anScadaInputRegs[3]
);
F_PackRealToRegs(
    rValue := GVL_Process.rActualFillOutput,
    nMsw   => GVL_IO.anScadaInputRegs[4],
    nLsw   => GVL_IO.anScadaInputRegs[5]
);
F_PackRealToRegs(
    rValue := GVL_Process.rActualDrainOutput,
    nMsw   => GVL_IO.anScadaInputRegs[6],
    nLsw   => GVL_IO.anScadaInputRegs[7]
);
GVL_IO.anScadaInputRegs[8] := TO_UINT(GVL_Process.eMachineState);
GVL_IO.anScadaInputRegs[9] := GVL_Process.nAlarmCode;
GVL_IO.anScadaInputRegs[10] := GVL_Process.nPlcHeartbeat;
