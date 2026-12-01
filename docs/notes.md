### **Modbus Memory Areas**

Modbus defines four standard memory areas:

| Area                     | Stores           | Access     |
| ------------------------ | ---------------- | ---------- |
| Coils (`0x`)             | Boolean (ON/OFF) | Read/Write |
| Discrete Inputs (`1x`)   | Boolean (ON/OFF) | Read Only  |
| Input Registers (`3x`)   | 16-bit values    | Read Only  |
| Holding Registers (`4x`) | 16-bit values    | Read/Write |

#### **Remember:**

- Every area has its own address space (65,536 addresses / area).
- **Each address identifies one storage location**: 
  - **Coils (0x) / Discrete Inputs (1x)**: One bit.
  - **Input (3x) / Holding Registers (4x)**: One 16-bit register.
- Not every Modbus device needs to implement all four areas.

### **Standard Modbus Function Codes**

| Function Code | Operation                | Memory Area              | Description                                      |
| ------------- | ------------------------ | ------------------------ | ------------------------------------------------ |
| **FC 01**     | Read Coils               | Coils (`0x`)             | Reads Boolean bits.                              |
| **FC 02**     | Read Discrete Inputs     | Discrete Inputs (`1x`)   | Reads Boolean bits.                              |
| **FC 03**     | Read Holding Registers   | Holding Registers (`4x`) | Reads 16-bit registers.                          |
| **FC 04**     | Read Input Registers     | Input Registers (`3x`)   | Reads 16-bit registers.                          |
| **FC 05**     | Write Single Coil        | Coils (`0x`)             | Writes one Boolean bit.                          |
| **FC 06**     | Write Single Register    | Holding Registers (`4x`) | Writes one 16-bit register.                      |
| **FC 15**     | Write Multiple Coils     | Coils (`0x`)             | Writes multiple Boolean bits in one request.     |
| **FC 16**     | Write Multiple Registers | Holding Registers (`4x`) | Writes multiple 16-bit registers in one request. |

These are standard Modbus function codes, not custom PLC commands.
