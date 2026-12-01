fbSimClient(xEnable := xEnableComms);
fbScadaServer(xEnable := xEnableComms);

// FactoryForge simulation inputs
GVL_Process.xTankFault := GVL_IO.axSimDiscreteInputs[0];
GVL_Process.xSimCommsOk := fbSimClient.xCommsOk;
rRawSimLevel := F_UnpackPercentReg(
    nMsw      := GVL_IO.anSimInputRegs[0],
    nLsw      := GVL_IO.anSimInputRegs[1],
    rFallback := GVL_Process.rTankLevel,
    xValid    => xSimLevelValid
);

// SCADA inputs
GVL_Process.xMachineCommand := GVL_IO.axScadaCoils[0];

GVL_Process.rFillCommand := F_UnpackPercentReg(
    nMsw      := GVL_IO.anScadaHoldingRegs[0],
    nLsw      := GVL_IO.anScadaHoldingRegs[1],
    rFallback := 0.0,
    xValid    => xCmdValid
);
IF NOT xCmdValid THEN
    GVL_IO.anScadaHoldingRegs[0] := 0;
    GVL_IO.anScadaHoldingRegs[1] := 0;
END_IF

GVL_Process.rDrainCommand := F_UnpackPercentReg(
    nMsw      := GVL_IO.anScadaHoldingRegs[2],
    nLsw      := GVL_IO.anScadaHoldingRegs[3],
    rFallback := 0.0,
    xValid    => xCmdValid
);
IF NOT xCmdValid THEN
    GVL_IO.anScadaHoldingRegs[2] := 0;
    GVL_IO.anScadaHoldingRegs[3] := 0;
END_IF

// AlarmThreshold defaults internally to 80.0% until SCADA's first non-zero write.
IF GVL_Process.xThresholdSynced OR (GVL_IO.anScadaHoldingRegs[4] <> 0) OR (GVL_IO.anScadaHoldingRegs[5] <> 0) THEN
    GVL_Process.rAlarmThreshold := F_UnpackPercentReg(
        nMsw      := GVL_IO.anScadaHoldingRegs[4],
        nLsw      := GVL_IO.anScadaHoldingRegs[5],
        rFallback := GVL_Process.rAlarmThreshold,
        xValid    => xThreshValid
    );
    IF xThreshValid THEN
        GVL_Process.xThresholdSynced := TRUE;
    ELSIF GVL_Process.xThresholdSynced THEN
        F_PackRealToRegs(
            rValue := GVL_Process.rAlarmThreshold,
            nMsw   => GVL_IO.anScadaHoldingRegs[4],
            nLsw   => GVL_IO.anScadaHoldingRegs[5]
        );
    ELSE
        GVL_IO.anScadaHoldingRegs[4] := 0;
        GVL_IO.anScadaHoldingRegs[5] := 0;
    END_IF
ELSE
    GVL_Process.rAlarmThreshold := GVL_Process.c_rDefaultAlarmThreshold;
END_IF
