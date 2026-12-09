library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity RAM_8x256 is
    port (
        CLK     : in  std_logic;
        DIN     : in  std_logic_vector(7 downto 0);
        ADDR    : in  std_logic_vector(7 downto 0);
        WE      : in  std_logic;
        DOUT    : out std_logic_vector(7 downto 0);
        POS_255 : out std_logic_vector(7 downto 0)
    );
end entity RAM_8x256;

architecture rtl of RAM_8x256 is
    type RAM_t is array (0 to 255) of std_logic_vector(7 downto 0);
    signal read_address : std_logic_vector(7 downto 0) := (others => '0');

    -- Fibonacci demo program (0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233)
    -- Stops automatically via overflow flag (bcs) before exceeding 8-bit unsigned range
    constant fibonacci_ram : RAM_t := (
        0  => "10000011", -- 0x00: ldi Ra, 0x00    (F_n = 0)
        1  => "00000000", -- 0x01: 0x00
        2  => "10000111", -- 0x02: ldi Rb, 0x01    (F_{n+1} = 1)
        3  => "00000001", -- 0x03: 0x01
        4  => "10001111", -- 0x04: ldi Rd, 0x0F    (Rd = end-of-sequence address)
        5  => "00001111", -- 0x05: 0x0F
        6  => "10000010", -- 0x06: st  Ra, 0xFF    (LOOP: display F_n on LCD Line 2)
        7  => "11111111", -- 0x07: 0xFF
        8  => "10111000", -- 0x08: mov Rc, Ra      (Rc = F_n)
        9  => "00001001", -- 0x09: add Rc, Rb      (Rc = F_n + F_{n+1}; sets OVERFLOW if > 255)
        10 => "10110001", -- 0x0A: mov Ra, Rb      (Ra = F_{n+1}; mov preserves flags)
        11 => "10110110", -- 0x0B: mov Rb, Rc      (Rb = F_n + F_{n+1}; mov preserves flags)
        12 => "11011100", -- 0x0C: bcs Rd          (if overflow, jump to 0x0F)
        13 => "11000000", -- 0x0D: jmp 0x06        (repeat LOOP)
        14 => "00000110", -- 0x0E: 0x06
        15 => "10000010", -- 0x0F: st  Ra, 0xFF    (DONE: display last valid term 233)
        16 => "11111111", -- 0x10: 0xFF
        17 => "11111111", -- 0x11: halt            (freeze execution)
        others => (others => '0')
    );
    -- ISA verification program; writes 0x0F -> 0x0B -> 0x1E -> 0x2A to MEM[255]
    constant isa_ram : RAM_t := (
        -- Arithmetic and direct store (MEM[255] <- 15)
        0  => "10000011", -- 0x00: ldi Ra, 10
        1  => "00001010", -- 0x01: 10
        2  => "10000111", -- 0x02: ldi Rb, 5
        3  => "00000101", -- 0x03: 5
        4  => "00000001", -- 0x04: add Ra, Rb       (Ra = 15)
        5  => "10000010", -- 0x05: st  Ra, 255
        6  => "11111111", -- 0x06: 255              (MEM[255] = 0x0F)
        7  => "00010001", -- 0x07: sub Ra, Rb       (Ra = 10)
        8  => "00100000", -- 0x08: inc Ra           (Ra = 11)
        9  => "00100101", -- 0x09: dec Rb           (Rb = 4)

        -- Stack, register move, and indirect memory access (MEM[255] <- 11)
        10 => "10000000", -- 0x0A: push Ra          (MEM[254] = 11, SP = 253)
        11 => "10001001", -- 0x0B: pop  Rc          (Rc = 11, SP = 254)
        12 => "10111110", -- 0x0C: mov  Rd, Rc      (Rd = 11)
        13 => "10001011", -- 0x0D: ldi  Rc, 200
        14 => "11001000", -- 0x0E: 200
        15 => "10101110", -- 0x0F: str  Rd, [Rc]    (MEM[200] = 11)
        16 => "10001111", -- 0x10: ldi  Rd, 0
        17 => "00000000", -- 0x11: 0
        18 => "10011110", -- 0x12: ldr  Rd, [Rc]    (Rd = 11)
        19 => "10001110", -- 0x13: st   Rd, 255
        20 => "11111111", -- 0x14: 255              (MEM[255] = 0x0B)

        -- Bitwise logic, nop, unused opcode, and bz branch
        21 => "10000011", -- 0x15: ldi Ra, 0xAA
        22 => "10101010", -- 0x16: 0xAA
        23 => "10000111", -- 0x17: ldi Rb, 0x0F
        24 => "00001111", -- 0x18: 0x0F
        25 => "00110001", -- 0x19: and Ra, Rb       (Ra = 0x0A)
        26 => "01000001", -- 0x1A: or  Ra, Rb       (Ra = 0x0F)
        27 => "01010000", -- 0x1B: not Ra           (Ra = 0xF0)
        28 => "01100000", -- 0x1C: xor Ra, Ra       (Ra = 0x00, Z = 1)
        29 => "11110000", -- 0x1D: nop              (flags preserved)
        30 => "00100010", -- 0x1E: unused opcode    (must behave as nop)
        31 => "10001011", -- 0x1F: ldi Rc, 36
        32 => "00100100", -- 0x20: 36 (0x24)
        33 => "11001010", -- 0x21: bz  Rc           (taken -> 0x24)
        34 => "10000110", -- 0x22: st  Rb, 255      (skipped)
        35 => "11111111", -- 0x23: 255

        -- Rotate/shift operations and bcs branch
        36 => "10000011", -- 0x24: ldi Ra, 0x81
        37 => "10000001", -- 0x25: 0x81
        38 => "01110000", -- 0x26: rol Ra           (Ra = 0x03, OVF = 1)
        39 => "10001011", -- 0x27: ldi Rc, 43
        40 => "00101011", -- 0x28: 43 (0x2B)
        41 => "11011000", -- 0x29: bcs Rc           (taken -> 0x2B)
        42 => "11111111", -- 0x2A: halt             (skipped)
        43 => "01110001", -- 0x2B: ror Ra           (Ra = 0x81, OVF = 1)
        44 => "01110010", -- 0x2C: lsl Ra           (Ra = 0x02, OVF = 1)
        45 => "01110011", -- 0x2D: lsr Ra           (Ra = 0x01, OVF = 0)

        -- Countdown loop using bnz: 3 * 10 = 30 (MEM[255] <- 30)
        46 => "10000011", -- 0x2E: ldi Ra, 0
        47 => "00000000", -- 0x2F: 0
        48 => "10000111", -- 0x30: ldi Rb, 10
        49 => "00001010", -- 0x31: 10
        50 => "10001011", -- 0x32: ldi Rc, 3
        51 => "00000011", -- 0x33: 3
        52 => "10001111", -- 0x34: ldi Rd, 54
        53 => "00110110", -- 0x35: 54 (0x36)
        54 => "00000001", -- 0x36: add Ra, Rb
        55 => "00101001", -- 0x37: dec Rc
        56 => "11001111", -- 0x38: bnz Rd           (loops back to 0x36)
        57 => "10000010", -- 0x39: st  Ra, 255
        58 => "11111111", -- 0x3A: 255              (MEM[255] = 0x1E)

        -- Unconditional jumps (jmp, jmpr) and final signature (MEM[255] <- 42)
        59 => "11000000", -- 0x3B: jmp 61
        60 => "00111101", -- 0x3C: 61 (0x3D)
        61 => "10001111", -- 0x3D: ldi Rd, 64
        62 => "01000000", -- 0x3E: 64 (0x40)
        63 => "11001101", -- 0x3F: jmpr Rd          (jumps to 0x40)
        64 => "10000011", -- 0x40: ldi Ra, 42
        65 => "00101010", -- 0x41: 42 (0x2A)
        66 => "10000010", -- 0x42: st  Ra, 255
        67 => "11111111", -- 0x43: 255              (MEM[255] = 0x2A)
        68 => "11111111", -- 0x44: halt
        others => (others => '0')
    );
	 
	 -- trabalho_final.asm
    constant final_ram : RAM_t := (
        0   => "11000000", --  24:                    .global @preinit
        1   => "00100000", --  24:                    jmp 32
        2   => "10000101", --  31:                    .byte 133
        3   => "01111010", --  32:                    .byte 122
        4   => "11111111", --  33:                    .byte 255
        5   => "00100001", --  34:                    .byte 33
        6   => "01001101", --  35:                    .byte 77
        7   => "01100011", --  36:                    .byte 99
        8   => "01100111", --  37:                    .byte 103
        9   => "11001000", --  38:                    .byte 200
        10  => "00000101", --  39:                    .byte 5
        11  => "00011001", --  40:                    .byte 25
        12  => "00000000", --  43: actual_idx:        .byte 0x00
        13  => "00000000", --  44: actual_addr:       .byte 0x00
        14  => "00000000", --  45: actual_value:      .byte 0x00
        15  => "00000000", --  46: last_addr:         .byte 0x00
        16  => "00000000", --  47: last_value:        .byte 0x00
        17  => "00000001", --  48: first_print:       .byte 0x01
        18  => "00000000", --
        19  => "00000000", --
        20  => "00000000", --
        21  => "00000000", --
        22  => "00000000", --
        23  => "00000000", --
        24  => "00000000", --
        25  => "00000000", --
        26  => "00000000", --
        27  => "00000000", --
        28  => "00000000", --
        29  => "00000000", --
        30  => "00000000", --
        31  => "00000000", --
        32  => "10001111", --  52: preinit:           ldi rd, @vector_pointer
        33  => "00000010", --  52: preinit:           2
        34  => "10001011", --  53:                    ldi rc, @actual_idx
        35  => "00001100", --  53:                    12
        36  => "10101110", --  54:                    str rd, [rc]
        37  => "11000000", --  56:                    jmp @init_print_vector
        38  => "01110010", --  56:                    114
        39  => "10001111", --  58: start:             ldi rd, @actual_idx
        40  => "00001100", --  58: start:             12
        41  => "10011111", --  59:                    ldr rd, [rd]
        42  => "10010011", --  60:                    ldr ra, [rd]
        43  => "10001011", --  62:                    ldi rc, @actual_addr
        44  => "00001101", --  62:                    13
        45  => "10101110", --  63:                    str rd, [rc]
        46  => "10001011", --  64:                    ldi rc, @actual_value
        47  => "00001110", --  64:                    14
        48  => "10100010", --  65:                    str ra, [rc]
        49  => "10001011", --  67:                    ldi rc, @incidx
        50  => "00111111", --  67:                    63
        51  => "10001000", --  68:                    push rc
        52  => "10001011", --  70: storeminav:        ldi rc, @last_addr
        53  => "00001111", --  70: storeminav:        15
        54  => "10101110", --  71:                    str rd, [rc]
        55  => "10001011", --  72:                    ldi rc, @last_value
        56  => "00010000", --  72:                    16
        57  => "10100010", --  73:                    str ra, [rc]
        58  => "10001011", --  79: printlcd:          ldi rc, @lcd
        59  => "11111111", --  79: printlcd:          255
        60  => "10100010", --  80:                    str ra, [rc]
        61  => "10001001", --  82:                    pop rc
        62  => "11001001", --  83:                    jmpr rc
        63  => "00101100", --  85: incidx:            inc rd
        64  => "10001011", --  86:                    ldi rc, @vector_end
        65  => "00001100", --  86:                    12
        66  => "01101011", --  87:                    xor rc, rd
        67  => "10001011", --  88:                    ldi rc, @end_vector
        68  => "01010011", --  88:                    83
        69  => "11011010", --  89:                    beq rc
        70  => "10010111", --  92:                    ldr rb, [rd]
        71  => "01100100", --  93:                    xor rb, ra
        72  => "10001011", --  94:                    ldi rc, @savemin
        73  => "01001101", --  94:                    77
        74  => "11101001", --  95:                    blt rc
        75  => "11000000", --  96:                    jmp @incidx
        76  => "00111111", --  96:                    63
        77  => "10010011", --  98: savemin:           ldr ra, [rd]
        78  => "10001011", -- 100:                    ldi rc, @incidx
        79  => "00111111", -- 100:                    63
        80  => "10001000", -- 101:                    push rc
        81  => "11000000", -- 103:                    jmp @storeminav
        82  => "00110100", -- 103:                    52
        83  => "10001111", -- 105: end_vector:        ldi rd, @actual_idx
        84  => "00001100", -- 105: end_vector:        12
        85  => "10011111", -- 106:                    ldr rd, [rd]
        86  => "00101100", -- 107:                    inc rd
        87  => "10001011", -- 109:                    ldi rc, @actual_idx
        88  => "00001100", -- 109:                    12
        89  => "10101110", -- 110:                    str rd, [rc]
        90  => "10001011", -- 112:                    ldi rc, @vector_end
        91  => "00001100", -- 112:                    12
        92  => "01101011", -- 113:                    xor rc, rd
        93  => "10001011", -- 114:                    ldi rc, @count_carry
        94  => "10010011", -- 114:                    147
        95  => "11011010", -- 115:                    beq rc
        96  => "11000000", -- 116:                    jmp @swap
        97  => "01100010", -- 116:                    98
        98  => "10000011", -- 120: swap:              ldi ra, @actual_value
        99  => "00001110", -- 120: swap:              14
        100 => "10010000", -- 121:                    ldr ra, [ra]
        101 => "10000111", -- 122:                    ldi rb, @last_addr
        102 => "00001111", -- 122:                    15
        103 => "10010101", -- 123:                    ldr rb, [rb]
        104 => "10100001", -- 124:                    str ra, [rb]
        105 => "10000011", -- 126:                    ldi ra, @last_value
        106 => "00010000", -- 126:                    16
        107 => "10010000", -- 127:                    ldr ra, [ra]
        108 => "10000111", -- 128:                    ldi rb, @actual_addr
        109 => "00001101", -- 128:                    13
        110 => "10010101", -- 129:                    ldr rb, [rb]
        111 => "10100001", -- 130:                    str ra, [rb]
        112 => "11000000", -- 132:                    jmp @start
        113 => "00100111", -- 132:                    39
        114 => "10001111", -- 136:                    ldi rd, @vector_pointer
        115 => "00000010", -- 136:                    2
        116 => "10001011", -- 137:                    ldi rc, @vector_end
        117 => "00001100", -- 137:                    12
        118 => "10010011", -- 139: print_vector:      ldr ra, [rd]
        119 => "00101100", -- 140:                    inc rd
        120 => "10000111", -- 142:                    ldi rb, @print_vector_f
        121 => "01111101", -- 142:                    125
        122 => "10000100", -- 143:                    push rb
        123 => "11000000", -- 144:                    jmp @printlcd
        124 => "00111010", -- 144:                    58
        125 => "10001011", -- 147:                    ldi rc, @vector_end
        126 => "00001100", -- 147:                    12
        127 => "01101011", -- 148:                    xor rc, rd
        128 => "10001011", -- 149:                    ldi rc, @notfirstprint
        129 => "10000101", -- 149:                    133
        130 => "11011010", -- 150:                    beq rc
        131 => "11000000", -- 151:                    jmp @print_vector
        132 => "01110110", -- 151:                    118
        133 => "10000000", -- 154:                    push ra
        134 => "10000100", -- 155:                    push rb
        135 => "10000011", -- 156:                    ldi ra, @first_print
        136 => "00010001", -- 156:                    17
        137 => "10010100", -- 157:                    ldr rb, [ra]
        138 => "00100101", -- 158:                    dec rb
        139 => "10100100", -- 159:                    str rb, [ra]
        140 => "10000101", -- 160:                    pop rb
        141 => "10000001", -- 161:                    pop ra
        142 => "10001111", -- 162:                    ldi rd, @start
        143 => "00100111", -- 162:                    39
        144 => "11001110", -- 163:                    bz rd
        145 => "11000000", -- 164:                    jmp @end
        146 => "10100000", -- 164:                    160
        147 => "10000011", -- 167:                    ldi ra, 0x00
        148 => "00000000", -- 167:                    0
        149 => "10000111", -- 168:                    ldi rb, 0x02
        150 => "00000010", -- 168:                    2
        151 => "00000001", -- 171:                    add ra, rb
        152 => "10001011", -- 172:                    ldi rc, @lcd
        153 => "11111111", -- 172:                    255
        154 => "10100010", -- 173:                    str ra, [rc]
        155 => "10001111", -- 175:                    ldi rd, @init_print_vector
        156 => "01110010", -- 175:                    114
        157 => "11011100", -- 176:                    bcs rd
        158 => "11000000", -- 177:                    jmp @count_carry_loop
        159 => "10010111", -- 177:                    151
        160 => "11111111", -- 179: end:               halt
        others => (others => '0')
    );
	 
	 -- fibonacci_ram; isa_ram; final_ram
	 signal ram : RAM_t := final_ram; 
begin

    p_ram : process (CLK)
    begin
        if falling_edge(CLK) then
            if WE = '1' then
                ram(to_integer(unsigned(ADDR))) <= DIN;
            end if;
            read_address <= ADDR;
        end if;
    end process p_ram;

    DOUT    <= ram(to_integer(unsigned(read_address)));
    POS_255 <= ram(255);

end architecture rtl;
