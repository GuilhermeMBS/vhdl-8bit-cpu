# 8-Bit CPU on Xilinx Spartan-3E FPGA (VHDL)

A custom **8-bit Von Neumann processor** designed from scratch in **VHDL** and synthesized for the **Xilinx Spartan-3E (`xc3s500e-4fg320`)** FPGA using Xilinx ISE. Developed during my 6th semester of college for the **Digital Computing (`ENG4448`)** course in collaboration with [João Pedro Capechi Telhado](https://github.com/joaocapechi).

The processor executes a custom 32-instruction ISA with an asynchronous 9-bit ALU, a 256-byte synchronous Block RAM, a 4-state Control Unit FSM, LED status indicators for flags/clock, and a real-time **16x2 character LCD** that disassembles the active instruction and displays memory-mapped I/O (`MEM[255]`).

## Key Features

* **Uniform 8-bit Architecture:** 8-bit data path, 8-bit addresses (256-byte address space), 4 general-purpose registers (`Ra`–`Rd`), and 5 special-purpose registers (`PC`, `SP`, `IR`, `MAR`, `MBR`).

* **Combinational 9-bit ALU (`ALU.vhd`):** Purely asynchronous arithmetic and logic unit using 9-bit unsigned extension for accurate `carry`/`borrow` detection, generating 6 status flags (`ZERO`, `NEGATIVE`, `OVERFLOW`, `EQUAL`, `GREATER`, `SMALLER`).

* **Zero-Wait-State Half-Cycle RAM Sync:** The CPU operates on `rising_edge(clk_cpu)` while `RAM_8x256` latches addresses and writes on `falling_edge(clk_cpu)`, allowing every instruction—including 2-byte instructions, indirect memory access, and stack operations—to complete in exactly **4 clock cycles** (`FETCH → DECODE → EXECUTE → WRITE`).

* **Hardware Stack:** Downward-growing stack with `SP` initialized at `0xFE` (`254`) to protect the memory-mapped LCD output at `0xFF` (`255`).

* **Real-Time 16x2 LCD Controller (`lcd_ctrl.vhd`):** Runs at 50 MHz with two-stage clock-domain-crossing synchronizers and atomic screen snapshots.

  * **Line 1:** Live Assembly disassembly of `IR` (including hex operands for `LDI`, `ST`, and `JMP`).

  * **Line 2:** Unsigned decimal value of `MEM[255]` converted via hardware Double Dabble (Binary-to-BCD).

* **Self-Checking Verification Suite:** Four automated VHDL testbenches validating the ALU, CPU+RAM, peripherals, and full top-level integration in ISim.

## Architecture Overview

```
main.vhd (Top-Level — 50 MHz | Constraints: main.ucf)
├── u_clk_div (clk_div.vhd)   ──> Configurable clock divider (2 Hz default / 50 Hz fast mode)
├── u_cpu     (CPU.vhd)       ──> Registers, flag FFs, and 4-state Control Unit FSM
│   └── u_alu (ALU.vhd)       ──> Combinational ALU (arithmetic, bitwise, shifts/rotates)
├── u_memory  (RAM.vhd)       ──> 256x8 synchronous RAM (falling-edge) + POS_255 I/O port
└── u_lcd     (lcd_ctrl.vhd)  ──> 4-bit ST7066U LCD driver with live disassembler & BCD
```

### Instruction Set Architecture (ISA)

Each instruction has a 1-byte base encoding: `[7:4] = Opcode`, `[3:2] = Rx`, `[1:0] = Ry / Sub-function`. Two-byte instructions (`ldi`, `st`, `jmp`) fetch an immediate or address byte from `PC + 1`.

| Category | Instructions | Notes |
| :--- | :--- | :--- |
| **Arithmetic** | `add`, `sub`, `inc`, `dec` | All operations routed through the ALU (`inc`/`dec` use `ALU_B = 1`); updates all 6 flags |
| **Bitwise & Shifts** | `and`, `or`, `not`, `xor`, `rol`, `ror`, `lsl`, `lsr` | Updates all 6 flags; shift/rotate carry-out drives `OVERFLOW` |
| **Memory & Stack** | `push`, `pop`, `st`, `ldi`, `ldr`, `str`, `mov` | Preserves ALU flags; `MEM[255]` writes directly to LCD Line 2 |
| **Control Flow** | `jmp`, `jmpr`, `bz`, `bnz`, `bcs`, `bcc`, `beq`, `bneq`, `bgt`, `blt`, `bneg` | Conditional branches jump to the address stored in `Rx` based on latched flags |
| **System** | `nop`, `halt` | All unused opcodes safely default to `nop`; `halt` (`0xFF`) freezes `PC` |

## Included Programs (`RAM.vhd`)

Three pre-assembled programs are included as constants in `RAM.vhd` and can be selected by changing a single initialization line (`signal ram : RAM_t := ...;`):

1. **`fibonacci_ram`:** Computes and displays the 8-bit Fibonacci sequence (`0, 1, 1, 2, ..., 144, 233`) on the LCD, halting automatically when `144 + 233` triggers the `OVERFLOW` flag (`bcs`).

2. **`isa_ram`:** Comprehensive ISA verification suite exercising arithmetic, stack (`push`/`pop`), indirect memory (`ldr`/`str`), logic, shifts/rotates, unused opcodes, loops, and jumps (writes milestones `15 → 11 → 30 → 42` to `MEM[255]`).

3. **`final_ram`:** Full Selection Sort algorithm over a 10-byte array in RAM using stack-based subroutine calls (`push` return address + `pop`/`jmpr`), followed by a carry-overflow counter and sorted array printout.

## Repository Structure

| File | Description |
| :--- | :--- |
| `main.vhd` | Top-level module interconnecting clock divider, CPU, RAM, LCD, and LEDs |
| `CPU.vhd` | Register file, special registers, flag flip-flops, and 4-state Control Unit FSM |
| `ALU.vhd` | Asynchronous 9-bit unsigned ALU and 6-flag generator |
| `RAM.vhd` | 256x8 synchronous RAM (`RAM_8x256`) with preloaded demo programs |
| `clk_div.vhd` | Parameterizable clock divider (`HALF_PERIOD_TICKS` generic) |
| `lcd_ctrl.vhd` | 50 MHz 4-bit LCD controller with live disassembler and Double Dabble BCD |
| `main.ucf` | Pin constraints for the Xilinx Spartan-3E Starter Board (`xc3s500e-4fg320`) |
| `tb_alu.vhd` | Automated testbench covering 24 ALU edge cases |
| `tb_cpu.vhd` | Automated CPU + RAM testbench (select `isa_ram` in `RAM.vhd`) |
| `tb_peripherals.vhd` | Automated `clk_div` and 4-bit LCD protocol testbench |
| `tb_main.vhd` | End-to-end system testbench running Fibonacci (select `fibonacci_ram` in `RAM.vhd`) |

## Simulation & Hardware Synthesis

### Running Simulations (Xilinx ISim)

1. Open the project in **Xilinx ISE** targeting `XC3S500E-4FG320`.

2. Switch to the **Simulation** view and run **Simulate Behavioral Model** on any testbench:

   * `tb_alu` — passes all 24 assertions (`run 300 ns`).

   * `tb_peripherals` — validates clock division and full LCD refresh passes (`run 30 us`).

   * `tb_cpu` — set `ram := isa_ram` in `RAM.vhd` and run `7 us`.

   * `tb_main` — set `ram := fibonacci_ram` in `RAM.vhd` and run `70 us`.

### Running on the Spartan-3E Board

1. In **Implementation** view, set `main.vhd` as the Top Module with `main.ucf` attached.

2. Adjust `CLK_DIV_HALF_TICKS` in `main.vhd` if needed (`12_500_000` for 2.0 s/instruction step-by-step viewing; `500_000` for 80 ms/instruction fast execution of `final_ram`).

3. Run **Generate Programming File** and program the FPGA via **iMPACT** (JTAG).

4. Use slide switch **`SW0` (`L13`)** to hold/release synchronous CPU reset.

### Hardware I/O Mapping

* **`SW0` (`L13`):** Active-high synchronous reset.

* **`LD7`–`LD0` (`F9`–`F12`):** `CLOCK`, `ZERO`, `NEGATIVE`, `OVERFLOW`, `EQUAL`, `GREATER`, `SMALLER`, unused (`LD0`).

* **16x2 LCD (`M18`, `L18`, `L17`, `M15`–`R15`, `D16`):** 4-bit interface with StrataFlash disabled (`SF_CE0 = '1'`).
