{attribute 'qualified_only'}
VAR_GLOBAL CONSTANT
    c_nScadaPort       : UINT := 502;
    c_nSimPort         : UINT := 5502;
    c_nSimUnitId       : UINT := 1;
    c_aSimIpAddr       : ARRAY [0..3] OF BYTE := [127, 0, 0, 1];
END_VAR

VAR_GLOBAL
    // SCADA Modbus TCP Server memory tables (127.0.0.1:502, non-overlapping)
    axScadaDiscreteInputs : ARRAY [0..3] OF BOOL;  // 1x0: TankFault, 1x1: HighLevelAlarm, 1x2: AlarmActive, 1x3: SimCommsOk
    axScadaCoils          : ARRAY [0..0] OF BOOL;  // 0x0: MachineCommand
    anScadaInputRegs      : ARRAY [0..10] OF UINT; // 3x0..1 Level, 2..3 RoC, 4..5 FillOut, 6..7 DrainOut, 8 State, 9 AlarmCode, 10 Heartbeat
    anScadaHoldingRegs    : ARRAY [0..5] OF UINT;  // 4x0..1 FillCmd, 2..3 DrainCmd, 4..5 AlarmThreshold

    // FactoryForge Sidecar Modbus TCP Client buffers (127.0.0.1:5502)
    axSimDiscreteInputs   : ARRAY [0..0] OF BOOL;  // 1x0: tank.fault
    axSimCoils            : ARRAY [0..1] OF BOOL;  // 0x0: beacon.beacon, 0x1: beacon.horn
    anSimInputRegs        : ARRAY [0..1] OF UINT;  // 3x0..1: tank.level (FLOAT32 ABCD)
    anSimHoldingRegs      : ARRAY [0..3] OF UINT;  // 4x0..1: tank.drain, 4x2..3: tank.fill (FLOAT32 ABCD)

    // ModbusFB ServerTCP data model (strictly separated 0x, 1x, 3x, 4x tables)
    aScadaDiSections   : ARRAY [0..0] OF ModbusFB.TableSection := [
        (uiStart := 0, uiNumDataItems := 4, pStartAddr := ADR(axScadaDiscreteInputs[0]), uiDataItemSize := 8)
    ];
    aScadaCoilSections : ARRAY [0..0] OF ModbusFB.TableSection := [
        (uiStart := 0, uiNumDataItems := 1, pStartAddr := ADR(axScadaCoils[0]), uiDataItemSize := 8)
    ];
    aScadaIrSections   : ARRAY [0..0] OF ModbusFB.TableSection := [
        (uiStart := 0, uiNumDataItems := 11, pStartAddr := ADR(anScadaInputRegs[0]), uiDataItemSize := 16)
    ];
    aScadaHrSections   : ARRAY [0..0] OF ModbusFB.TableSection := [
        (uiStart := 0, uiNumDataItems := 6, pStartAddr := ADR(anScadaHoldingRegs[0]), uiDataItemSize := 16)
    ];
    stScadaDataModel   : ModbusFB.TableDefinitions := (
        tableDiscreteInputs   := (uiNumSections := 1, pSections := ADR(aScadaDiSections[0])),
        tableCoils            := (uiNumSections := 1, pSections := ADR(aScadaCoilSections[0])),
        tableInputRegisters   := (uiNumSections := 1, pSections := ADR(aScadaIrSections[0])),
        tableHoldingRegisters := (uiNumSections := 1, pSections := ADR(aScadaHrSections[0]))
    );
END_VAR
