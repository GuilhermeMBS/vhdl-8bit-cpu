library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_ctrl is
    generic (
        -- Set to true only in testbenches to shorten millisecond LCD delays
        SIM_MODE : boolean := false
    );
    port (
        clk        : in  std_logic;
        ir_in      : in  std_logic_vector(7 downto 0);
        operand_in : in  std_logic_vector(7 downto 0);
        pos_255_in : in  std_logic_vector(7 downto 0);
        sf_ce0     : out std_logic;
        sf_d       : out std_logic_vector(11 downto 8);
        lcd_e      : out std_logic;
        lcd_rs     : out std_logic;
        lcd_rw     : out std_logic
    );
end entity lcd_ctrl;

architecture behavioral of lcd_ctrl is
    type line_bytes_t is array (0 to 15) of std_logic_vector(7 downto 0);

    type init_step_t is record
        nibble     : std_logic_vector(3 downto 0);
        wait_ticks : natural range 0 to 750_000;
    end record init_step_t;

    type init_table_t is array (0 to 11) of init_step_t;

    -- Spartan-3E ST7066U 4-bit initialization sequence at 50 MHz
    constant INIT_TABLE : init_table_t := (
        0  => (nibble => "0011", wait_ticks => 205_000), -- 4.1 ms
        1  => (nibble => "0011", wait_ticks => 5_000),   -- 100 us
        2  => (nibble => "0011", wait_ticks => 2_000),   -- 40 us
        3  => (nibble => "0010", wait_ticks => 2_000),   -- Enter 4-bit mode
        4  => (nibble => "0010", wait_ticks => 50),      -- Function Set 0x28 (high)
        5  => (nibble => "1000", wait_ticks => 2_000),   -- Function Set 0x28 (low)
        6  => (nibble => "0000", wait_ticks => 50),      -- Entry Mode 0x06 (high)
        7  => (nibble => "0110", wait_ticks => 2_000),   -- Entry Mode 0x06 (low)
        8  => (nibble => "0000", wait_ticks => 50),      -- Display On 0x0C, cursor off (high)
        9  => (nibble => "1100", wait_ticks => 2_000),   -- Display On 0x0C (low)
        10 => (nibble => "0000", wait_ticks => 50),      -- Clear Display 0x01 (high)
        11 => (nibble => "0001", wait_ticks => 82_000)   -- Clear Display 0x01 (1.64 ms)
    );

    function sim_ticks(hw_ticks : natural; sim : boolean) return natural is
    begin
        if sim then
            return 2;
        else
            return hw_ticks;
        end if;
    end function sim_ticks;

    function str16_to_ascii(s : string(1 to 16)) return line_bytes_t is
        variable res : line_bytes_t;
    begin
        for i in 1 to 16 loop
            res(i - 1) := std_logic_vector(to_unsigned(character'pos(s(i)), 8));
        end loop;
        return res;
    end function str16_to_ascii;

    function reg_to_ascii(r : std_logic_vector(1 downto 0)) return std_logic_vector is
    begin
        case r is
            when "00"   => return x"61"; -- 'a'
            when "01"   => return x"62"; -- 'b'
            when "10"   => return x"63"; -- 'c'
            when others => return x"64"; -- 'd'
        end case;
    end function reg_to_ascii;

    function hex_to_ascii(n : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        case n is
            when x"0"   => return x"30";
            when x"1"   => return x"31";
            when x"2"   => return x"32";
            when x"3"   => return x"33";
            when x"4"   => return x"34";
            when x"5"   => return x"35";
            when x"6"   => return x"36";
            when x"7"   => return x"37";
            when x"8"   => return x"38";
            when x"9"   => return x"39";
            when x"A"   => return x"41";
            when x"B"   => return x"42";
            when x"C"   => return x"43";
            when x"D"   => return x"44";
            when x"E"   => return x"45";
            when others => return x"46";
        end case;
    end function hex_to_ascii;

    -- Double Dabble binary-to-BCD conversion for 8-bit unsigned values (0..255)
    function byte_to_bcd(val : std_logic_vector(7 downto 0)) return unsigned is
        variable shift_reg : unsigned(19 downto 0) := (others => '0');
    begin
        shift_reg(7 downto 0) := unsigned(val);
        for i in 0 to 7 loop
            if shift_reg(11 downto 8) >= 5 then
                shift_reg(11 downto 8) := shift_reg(11 downto 8) + 3;
            end if;
            if shift_reg(15 downto 12) >= 5 then
                shift_reg(15 downto 12) := shift_reg(15 downto 12) + 3;
            end if;
            if shift_reg(19 downto 16) >= 5 then
                shift_reg(19 downto 16) := shift_reg(19 downto 16) + 3;
            end if;
            shift_reg := shift_reg(18 downto 0) & '0';
        end loop;
        return shift_reg(19 downto 8);
    end function byte_to_bcd;

    function format_line1(
        ir_val : std_logic_vector(7 downto 0);
        op_val : std_logic_vector(7 downto 0)
    ) return line_bytes_t is
        variable line   : line_bytes_t;
        variable opcode : std_logic_vector(3 downto 0);
        variable rx     : std_logic_vector(1 downto 0);
        variable ry     : std_logic_vector(1 downto 0);
    begin
        opcode := ir_val(7 downto 4);
        rx     := ir_val(3 downto 2);
        ry     := ir_val(1 downto 0);
        line   := str16_to_ascii("NOP             ");

        case opcode is
            when "0000" =>
                line    := str16_to_ascii("ADD R_, R_      ");
                line(5) := reg_to_ascii(rx);
                line(9) := reg_to_ascii(ry);

            when "0001" =>
                line    := str16_to_ascii("SUB R_, R_      ");
                line(5) := reg_to_ascii(rx);
                line(9) := reg_to_ascii(ry);

            when "0010" =>
                if ry = "00" then
                    line    := str16_to_ascii("INC R_          ");
                    line(5) := reg_to_ascii(rx);
                elsif ry = "01" then
                    line    := str16_to_ascii("DEC R_          ");
                    line(5) := reg_to_ascii(rx);
                end if;

            when "0011" =>
                line    := str16_to_ascii("AND R_, R_      ");
                line(5) := reg_to_ascii(rx);
                line(9) := reg_to_ascii(ry);

            when "0100" =>
                line    := str16_to_ascii("OR R_, R_       ");
                line(4) := reg_to_ascii(rx);
                line(8) := reg_to_ascii(ry);

            when "0101" =>
                if ry = "00" then
                    line    := str16_to_ascii("NOT R_          ");
                    line(5) := reg_to_ascii(rx);
                end if;

            when "0110" =>
                line    := str16_to_ascii("XOR R_, R_      ");
                line(5) := reg_to_ascii(rx);
                line(9) := reg_to_ascii(ry);

            when "0111" =>
                case ry is
                    when "00"   => line := str16_to_ascii("ROL R_          ");
                    when "01"   => line := str16_to_ascii("ROR R_          ");
                    when "10"   => line := str16_to_ascii("LSL R_          ");
                    when others => line := str16_to_ascii("LSR R_          ");
                end case;
                line(5) := reg_to_ascii(rx);

            when "1000" =>
                case ry is
                    when "00" =>
                        line    := str16_to_ascii("PUSH R_         ");
                        line(6) := reg_to_ascii(rx);
                    when "01" =>
                        line    := str16_to_ascii("POP R_          ");
                        line(5) := reg_to_ascii(rx);
                    when "10" =>
                        line     := str16_to_ascii("ST R_, 0x__     ");
                        line(4)  := reg_to_ascii(rx);
                        line(9)  := hex_to_ascii(op_val(7 downto 4));
                        line(10) := hex_to_ascii(op_val(3 downto 0));
                    when others =>
                        line     := str16_to_ascii("LDI R_, 0x__    ");
                        line(5)  := reg_to_ascii(rx);
                        line(10) := hex_to_ascii(op_val(7 downto 4));
                        line(11) := hex_to_ascii(op_val(3 downto 0));
                end case;

            when "1001" =>
                line     := str16_to_ascii("LDR R_, [R_]    ");
                line(5)  := reg_to_ascii(rx);
                line(10) := reg_to_ascii(ry);

            when "1010" =>
                line     := str16_to_ascii("STR R_, [R_]    ");
                line(5)  := reg_to_ascii(rx);
                line(10) := reg_to_ascii(ry);

            when "1011" =>
                line    := str16_to_ascii("MOV R_, R_      ");
                line(5) := reg_to_ascii(rx);
                line(9) := reg_to_ascii(ry);

            when "1100" =>
                case ry is
                    when "00" =>
                        if rx = "00" then
                            line    := str16_to_ascii("JMP 0x__        ");
                            line(6) := hex_to_ascii(op_val(7 downto 4));
                            line(7) := hex_to_ascii(op_val(3 downto 0));
                        end if;
                    when "01" =>
                        line    := str16_to_ascii("JMPR R_         ");
                        line(6) := reg_to_ascii(rx);
                    when "10" =>
                        line    := str16_to_ascii("BZ R_           ");
                        line(4) := reg_to_ascii(rx);
                    when others =>
                        line    := str16_to_ascii("BNZ R_          ");
                        line(5) := reg_to_ascii(rx);
                end case;

            when "1101" =>
                case ry is
                    when "00" =>
                        line    := str16_to_ascii("BCS R_          ");
                        line(5) := reg_to_ascii(rx);
                    when "01" =>
                        line    := str16_to_ascii("BCC R_          ");
                        line(5) := reg_to_ascii(rx);
                    when "10" =>
                        line    := str16_to_ascii("BEQ R_          ");
                        line(5) := reg_to_ascii(rx);
                    when others =>
                        line    := str16_to_ascii("BNEQ R_         ");
                        line(6) := reg_to_ascii(rx);
                end case;

            when "1110" =>
                case ry is
                    when "00" =>
                        line    := str16_to_ascii("BGT R_          ");
                        line(5) := reg_to_ascii(rx);
                    when "01" =>
                        line    := str16_to_ascii("BLT R_          ");
                        line(5) := reg_to_ascii(rx);
                    when "10" =>
                        line    := str16_to_ascii("BNEG R_         ");
                        line(6) := reg_to_ascii(rx);
                    when others =>
                        null;
                end case;

            when "1111" =>
                if ir_val = x"FF" then
                    line := str16_to_ascii("HALT            ");
                end if;

            when others =>
                null;
        end case;

        return line;
    end function format_line1;

    function format_line2(pos_val : std_logic_vector(7 downto 0)) return line_bytes_t is
        variable line : line_bytes_t;
        variable bcd  : unsigned(11 downto 0);
    begin
        bcd      := byte_to_bcd(pos_val);
        line     := str16_to_ascii("MEM[255] ___    ");
        line(9)  := "0011" & std_logic_vector(bcd(11 downto 8));
        line(10) := "0011" & std_logic_vector(bcd(7 downto 4));
        line(11) := "0011" & std_logic_vector(bcd(3 downto 0));
        return line;
    end function format_line2;

    constant POWER_WAIT_TICKS : natural := sim_ticks(750_000, SIM_MODE);
    constant E_PULSE_TICKS    : natural := sim_ticks(12, SIM_MODE);
    constant NIBBLE_GAP_TICKS : natural := sim_ticks(50, SIM_MODE);
    constant BYTE_GAP_TICKS   : natural := sim_ticks(2_000, SIM_MODE);

    type fsm_t is (
        POWER_WAIT,
        INIT_SETUP,
        INIT_HOLD,
        INIT_PULSE,
        INIT_POST,
        REFRESH_SNAPSHOT,
        SEND_SETUP,
        SEND_HOLD,
        SEND_PULSE,
        SEND_POST
    );

    signal state       : fsm_t                      := POWER_WAIT;
    signal counter     : unsigned(19 downto 0)      := (others => '0');
    signal init_step   : natural range 0 to 11      := 0;
    signal refresh_idx : natural range 0 to 33      := 0;
    signal nibble_sel  : std_logic                  := '0'; -- '0' = high nibble, '1' = low nibble

    -- Two-stage synchronizer for slow CPU-domain inputs crossing into 50 MHz LCD domain
    signal ir_sync1, ir_sync2   : std_logic_vector(7 downto 0) := (others => '0');
    signal op_sync1, op_sync2   : std_logic_vector(7 downto 0) := (others => '0');
    signal pos_sync1, pos_sync2 : std_logic_vector(7 downto 0) := (others => '0');

    -- Stable snapshot held across one complete 2-line refresh pass
    signal ir_snap  : std_logic_vector(7 downto 0) := (others => '0');
    signal op_snap  : std_logic_vector(7 downto 0) := (others => '0');
    signal pos_snap : std_logic_vector(7 downto 0) := (others => '0');

    signal line1_cur : line_bytes_t;
    signal line2_cur : line_bytes_t;

    signal sf_d_reg   : std_logic_vector(3 downto 0) := (others => '0');
    signal lcd_e_reg  : std_logic                    := '0';
    signal lcd_rs_reg : std_logic                    := '0';
begin

    line1_cur <= format_line1(ir_snap, op_snap);
    line2_cur <= format_line2(pos_snap);

    p_sync : process (clk)
    begin
        if rising_edge(clk) then
            ir_sync1  <= ir_in;
            ir_sync2  <= ir_sync1;
            op_sync1  <= operand_in;
            op_sync2  <= op_sync1;
            pos_sync1 <= pos_255_in;
            pos_sync2 <= pos_sync1;
        end if;
    end process p_sync;

    p_lcd_fsm : process (clk)
        variable cur_byte   : std_logic_vector(7 downto 0);
        variable cur_rs     : std_logic;
        variable wait_limit : natural range 0 to 750_000;
    begin
        if rising_edge(clk) then
            case state is
                when POWER_WAIT =>
                    lcd_e_reg  <= '0';
                    lcd_rs_reg <= '0';
                    if counter = to_unsigned(POWER_WAIT_TICKS - 1, counter'length) then
                        counter   <= (others => '0');
                        init_step <= 0;
                        state     <= INIT_SETUP;
                    else
                        counter <= counter + 1;
                    end if;

                when INIT_SETUP =>
                    lcd_rs_reg <= '0';
                    sf_d_reg   <= INIT_TABLE(init_step).nibble;
                    counter    <= (others => '0');
                    state      <= INIT_HOLD;

                when INIT_HOLD =>
                    -- Two 50 MHz cycles (40 ns) guarantee RS and data setup time before E rises
                    if counter = to_unsigned(1, counter'length) then
                        counter <= (others => '0');
                        state   <= INIT_PULSE;
                    else
                        counter <= counter + 1;
                    end if;

                when INIT_PULSE =>
                    lcd_e_reg <= '1';
                    if counter = to_unsigned(E_PULSE_TICKS - 1, counter'length) then
                        counter <= (others => '0');
                        state   <= INIT_POST;
                    else
                        counter <= counter + 1;
                    end if;

                when INIT_POST =>
                    lcd_e_reg  <= '0';
                    wait_limit := sim_ticks(INIT_TABLE(init_step).wait_ticks, SIM_MODE);
                    if counter = to_unsigned(wait_limit - 1, counter'length) then
                        counter <= (others => '0');
                        if init_step = 11 then
                            state <= REFRESH_SNAPSHOT;
                        else
                            init_step <= init_step + 1;
                            state     <= INIT_SETUP;
                        end if;
                    else
                        counter <= counter + 1;
                    end if;

                when REFRESH_SNAPSHOT =>
                    ir_snap     <= ir_sync2;
                    op_snap     <= op_sync2;
                    pos_snap    <= pos_sync2;
                    refresh_idx <= 0;
                    nibble_sel  <= '0';
                    counter     <= (others => '0');
                    state       <= SEND_SETUP;

                when SEND_SETUP =>
                    if refresh_idx = 0 then
                        cur_rs   := '0';
                        cur_byte := x"80"; -- Set DDRAM address to Line 1, col 0
                    elsif refresh_idx <= 16 then
                        cur_rs   := '1';
                        cur_byte := line1_cur(refresh_idx - 1);
                    elsif refresh_idx = 17 then
                        cur_rs   := '0';
                        cur_byte := x"C0"; -- Set DDRAM address to Line 2, col 0
                    else
                        cur_rs   := '1';
                        cur_byte := line2_cur(refresh_idx - 18);
                    end if;

                    lcd_rs_reg <= cur_rs;
                    if nibble_sel = '0' then
                        sf_d_reg <= cur_byte(7 downto 4);
                    else
                        sf_d_reg <= cur_byte(3 downto 0);
                    end if;

                    counter <= (others => '0');
                    state   <= SEND_HOLD;

                when SEND_HOLD =>
                    if counter = to_unsigned(1, counter'length) then
                        counter <= (others => '0');
                        state   <= SEND_PULSE;
                    else
                        counter <= counter + 1;
                    end if;

                when SEND_PULSE =>
                    lcd_e_reg <= '1';
                    if counter = to_unsigned(E_PULSE_TICKS - 1, counter'length) then
                        counter <= (others => '0');
                        state   <= SEND_POST;
                    else
                        counter <= counter + 1;
                    end if;

                when SEND_POST =>
                    lcd_e_reg <= '0';
                    if nibble_sel = '0' then
                        wait_limit := NIBBLE_GAP_TICKS;
                    else
                        wait_limit := BYTE_GAP_TICKS;
                    end if;

                    if counter = to_unsigned(wait_limit - 1, counter'length) then
                        counter <= (others => '0');
                        if nibble_sel = '0' then
                            nibble_sel <= '1';
                            state      <= SEND_SETUP;
                        else
                            nibble_sel <= '0';
                            if refresh_idx = 33 then
                                state <= REFRESH_SNAPSHOT;
                            else
                                refresh_idx <= refresh_idx + 1;
                                state       <= SEND_SETUP;
                            end if;
                        end if;
                    else
                        counter <= counter + 1;
                    end if;

                when others =>
                    state <= POWER_WAIT;
            end case;
        end if;
    end process p_lcd_fsm;

    sf_ce0 <= '1';
    lcd_rw <= '0';
    lcd_e  <= lcd_e_reg;
    lcd_rs <= lcd_rs_reg;
    sf_d   <= sf_d_reg;

end architecture behavioral;
