library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_peripherals is
end entity tb_peripherals;

architecture behavior of tb_peripherals is
    constant CLK_PERIOD : time := 20 ns;

    signal clk        : std_logic                    := '0';
    signal clk_slow   : std_logic;
    signal ir_in      : std_logic_vector(7 downto 0) := x"83"; -- LDI Ra, 0x--
    signal operand_in : std_logic_vector(7 downto 0) := x"64"; -- 0x64
    signal pos_255_in : std_logic_vector(7 downto 0) := x"1C"; -- 28 decimal
    signal sf_ce0     : std_logic;
    signal sf_d       : std_logic_vector(11 downto 8);
    signal lcd_e      : std_logic;
    signal lcd_rs     : std_logic;
    signal lcd_rw     : std_logic;
begin

    u_clk_div : entity work.clk_div(behavioral)
        generic map (
            HALF_PERIOD_TICKS => 4
        )
        port map (
            clk_in  => clk,
            clk_out => clk_slow
        );

    u_lcd : entity work.lcd_ctrl(behavioral)
        generic map (
            SIM_MODE => true
        )
        port map (
            clk        => clk,
            ir_in      => ir_in,
            operand_in => operand_in,
            pos_255_in => pos_255_in,
            sf_ce0     => sf_ce0,
            sf_d       => sf_d,
            lcd_e      => lcd_e,
            lcd_rs     => lcd_rs,
            lcd_rw     => lcd_rw
        );

    p_clk : process
    begin
        clk <= '0';
        wait for CLK_PERIOD / 2;
        clk <= '1';
        wait for CLK_PERIOD / 2;
    end process p_clk;

    p_check_div : process
        variable prev_clk : std_logic := '0';
        variable toggles  : natural   := 0;
    begin
        for i in 1 to 20 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            if clk_slow /= prev_clk then
                toggles  := toggles + 1;
                prev_clk := clk_slow;
            end if;
        end loop;

        assert toggles = 5
            report "FAIL: clk_div did not toggle at the expected interval"
            severity error;
        wait;
    end process p_check_div;

    p_check_lcd : process
        procedure read_lcd_byte(
            variable out_rs   : out std_logic;
            variable out_byte : out std_logic_vector(7 downto 0)
        ) is
            variable hi_nib : std_logic_vector(3 downto 0);
            variable lo_nib : std_logic_vector(3 downto 0);
            variable rs_hi  : std_logic;
            variable rs_lo  : std_logic;
        begin
            wait until falling_edge(lcd_e);
            hi_nib := sf_d;
            rs_hi  := lcd_rs;

            wait until falling_edge(lcd_e);
            lo_nib := sf_d;
            rs_lo  := lcd_rs;

            assert rs_hi = rs_lo
                report "FAIL: LCD_RS changed between high and low nibbles"
                severity error;

            out_rs   := rs_hi;
            out_byte := hi_nib & lo_nib;
        end procedure read_lcd_byte;

        procedure check_refresh_pass(
            constant exp_line1    : in string(1 to 16);
            constant exp_line2    : in string(1 to 16);
            constant trigger_next : in boolean
        ) is
            variable rx_rs   : std_logic;
            variable rx_byte : std_logic_vector(7 downto 0);
            variable exp_ch  : std_logic_vector(7 downto 0);
        begin
            -- Command 0x80: Line 1
            read_lcd_byte(rx_rs, rx_byte);
            assert rx_rs = '0' and rx_byte = x"80"
                report "FAIL: expected Line 1 address command 0x80"
                severity error;

            -- Line 1 characters
            for i in 1 to 16 loop
                read_lcd_byte(rx_rs, rx_byte);
                exp_ch := std_logic_vector(to_unsigned(character'pos(exp_line1(i)), 8));
                assert rx_rs = '1' and rx_byte = exp_ch
                    report "FAIL: Line 1 character mismatch at index " & integer'image(i)
                    severity error;
            end loop;

            -- Command 0xC0: Line 2
            read_lcd_byte(rx_rs, rx_byte);
            assert rx_rs = '0' and rx_byte = x"C0"
                report "FAIL: expected Line 2 address command 0xC0"
                severity error;

            if trigger_next then
                -- Change inputs mid-pass so the next snapshot picks up HALT and 255
                ir_in      <= x"FF";
                operand_in <= x"00";
                pos_255_in <= x"FF";
            end if;

            -- Line 2 characters
            for i in 1 to 16 loop
                read_lcd_byte(rx_rs, rx_byte);
                exp_ch := std_logic_vector(to_unsigned(character'pos(exp_line2(i)), 8));
                assert rx_rs = '1' and rx_byte = exp_ch
                    report "FAIL: Line 2 character mismatch at index " & integer'image(i)
                    severity error;
            end loop;
        end procedure check_refresh_pass;
    begin
        -- Allow initial concurrent assignments inside lcd_ctrl to settle
        wait for 1 ns;

        assert sf_ce0 = '1' and lcd_rw = '0'
            report "FAIL: SF_CE0 must be '1' and LCD_RW must be '0'"
            severity error;

        -- Skip the 12 initialization nibbles (all with RS = '0')
        for step in 0 to 11 loop
            wait until falling_edge(lcd_e);
            assert lcd_rs = '0'
                report "FAIL: LCD_RS must be '0' during initialization"
                severity error;
        end loop;

        -- Pass 1: LDI Ra, 0x64 and MEM[255] 028
        check_refresh_pass("LDI Ra, 0x64    ", "MEM[255] 028    ", true);

        -- Pass 2: HALT and MEM[255] 255
        check_refresh_pass("HALT            ", "MEM[255] 255    ", false);

        report "ALL PERIPHERAL (CLK_DIV + LCD) TESTS PASSED SUCCESSFULLY." severity note;
        wait;
    end process p_check_lcd;

end architecture behavior;
