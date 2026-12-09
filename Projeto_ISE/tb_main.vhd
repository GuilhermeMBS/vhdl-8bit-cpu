library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_main is
end entity tb_main;

architecture behavior of tb_main is
    constant CLK_PERIOD : time := 20 ns;

    signal clk    : std_logic := '0';
    signal reset  : std_logic := '1';
    signal led    : std_logic_vector(7 downto 0);
    signal sf_ce0 : std_logic;
    signal sf_d   : std_logic_vector(11 downto 8);
    signal lcd_e  : std_logic;
    signal lcd_rs : std_logic;
    signal lcd_rw : std_logic;
begin

    uut : entity work.main(behavioral)
        generic map (
            CLK_DIV_HALF_TICKS => 2,
            LCD_SIM_MODE       => true
        )
        port map (
            clk    => clk,
            reset  => reset,
            led    => led,
            sf_ce0 => sf_ce0,
            sf_d   => sf_d,
            lcd_e  => lcd_e,
            lcd_rs => lcd_rs,
            lcd_rw => lcd_rw
        );

    p_clk : process
    begin
        clk <= '0';
        wait for CLK_PERIOD / 2;
        clk <= '1';
        wait for CLK_PERIOD / 2;
    end process p_clk;

    p_reset : process
    begin
        -- Hold reset across two full slow-clock cycles (2 * 80 ns = 160 ns)
        reset <= '1';
        wait for 160 ns;
        reset <= '0';
        wait;
    end process p_reset;

    p_monitor : process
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

        variable rx_rs      : std_logic;
        variable rx_byte    : std_logic_vector(7 downto 0);
        variable line1_str  : string(1 to 16);
        variable line2_str  : string(1 to 16);
        variable found_halt : boolean := false;
    begin
        wait for 1 ns;

        assert sf_ce0 = '1' and lcd_rw = '0'
            report "FAIL: SF_CE0 must be '1' and LCD_RW must be '0'"
            severity error;

        -- Skip the 12 LCD initialization nibbles
        for step in 0 to 11 loop
            wait until falling_edge(lcd_e);
        end loop;

        -- Poll LCD refresh passes until Fibonacci completes and halts at 233
        for pass in 1 to 15 loop
            read_lcd_byte(rx_rs, rx_byte);
            assert rx_rs = '0' and rx_byte = x"80"
                report "FAIL: expected Line 1 address command 0x80"
                severity error;

            for i in 1 to 16 loop
                read_lcd_byte(rx_rs, rx_byte);
                assert rx_rs = '1'
                    report "FAIL: expected LCD_RS = '1' on Line 1 data"
                    severity error;
                line1_str(i) := character'val(to_integer(unsigned(rx_byte)));
            end loop;

            read_lcd_byte(rx_rs, rx_byte);
            assert rx_rs = '0' and rx_byte = x"C0"
                report "FAIL: expected Line 2 address command 0xC0"
                severity error;

            for i in 1 to 16 loop
                read_lcd_byte(rx_rs, rx_byte);
                assert rx_rs = '1'
                    report "FAIL: expected LCD_RS = '1' on Line 2 data"
                    severity error;
                line2_str(i) := character'val(to_integer(unsigned(rx_byte)));
            end loop;

            if line1_str = "HALT            " and line2_str = "MEM[255] 233    " then
                found_halt := true;
                exit;
            end if;
        end loop;

        assert found_halt
            report "FAIL: system did not reach HALT with MEM[255] = 233"
            severity error;

        -- Last ALU op was 144 + 233 = 377 (0x79): Z=0, N=0, OVF=1, EQ=0, GT=0, SM=1
        assert led(6 downto 1) = "001001"
            report "FAIL: unexpected final ALU flag LEDs at HALT"
            severity error;

        report "FULL SYSTEM (MAIN + FIBONACCI) TEST PASSED SUCCESSFULLY." severity note;
        wait;
    end process p_monitor;

end architecture behavior;
