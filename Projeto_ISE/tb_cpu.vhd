library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_cpu is
end entity tb_cpu;

architecture behavior of tb_cpu is
    constant CLK_PERIOD : time := 20 ns;

    signal clk           : std_logic := '0';
    signal reset         : std_logic := '1';
    signal ram_din       : std_logic_vector(7 downto 0);
    signal ram_dout      : std_logic_vector(7 downto 0);
    signal ram_addr      : std_logic_vector(7 downto 0);
    signal ram_we        : std_logic;
    signal pos_255       : std_logic_vector(7 downto 0);
    signal ir_out        : std_logic_vector(7 downto 0);
    signal operand_out   : std_logic_vector(7 downto 0);
    signal pc_out        : std_logic_vector(7 downto 0);
    signal flag_zero     : std_logic;
    signal flag_negative : std_logic;
    signal flag_overflow : std_logic;
    signal flag_equal    : std_logic;
    signal flag_greater  : std_logic;
    signal flag_smaller  : std_logic;
begin

    u_cpu : entity work.cpu(behavioral)
        port map (
            clk           => clk,
            reset         => reset,
            ram_din       => ram_din,
            ram_dout      => ram_dout,
            ram_addr      => ram_addr,
            ram_we        => ram_we,
            ir_out        => ir_out,
            operand_out   => operand_out,
            pc_out        => pc_out,
            flag_zero     => flag_zero,
            flag_negative => flag_negative,
            flag_overflow => flag_overflow,
            flag_equal    => flag_equal,
            flag_greater  => flag_greater,
            flag_smaller  => flag_smaller
        );

    u_ram : entity work.RAM_8x256(rtl)
        port map (
            CLK     => clk,
            DIN     => ram_din,
            ADDR    => ram_addr,
            WE      => ram_we,
            DOUT    => ram_dout,
            POS_255 => pos_255
        );

    p_clk : process
    begin
        clk <= '0';
        wait for CLK_PERIOD / 2;
        clk <= '1';
        wait for CLK_PERIOD / 2;
    end process p_clk;

    p_stim : process
        variable stage : integer range 0 to 4 := 0;
        variable prev  : std_logic_vector(7 downto 0) := x"00";
    begin
        -- Keep reset active across two full clock cycles
        reset <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        reset <= '0';

        -- Monitor MEM[255] milestones until program halts
        for cycle in 1 to 260 loop
            wait until rising_edge(clk);

            if pos_255 /= prev then
                case stage is
                    when 0 =>
                        assert pos_255 = x"0F"
                            report "FAIL: expected first MEM[255] write to be 0x0F (15)"
                            severity error;
                        stage := 1;
                    when 1 =>
                        assert pos_255 = x"0B"
                            report "FAIL: expected second MEM[255] write to be 0x0B (11)"
                            severity error;
                        stage := 2;
                    when 2 =>
                        assert pos_255 = x"1E"
                            report "FAIL: expected third MEM[255] write to be 0x1E (30)"
                            severity error;
                        stage := 3;
                    when 3 =>
                        assert pos_255 = x"2A"
                            report "FAIL: expected final MEM[255] write to be 0x2A (42)"
                            severity error;
                        stage := 4;
                    when others =>
                        report "FAIL: unexpected extra write to MEM[255]"
                            severity error;
                end case;
                prev := pos_255;
            end if;
        end loop;

        -- Verify all milestones were reached and CPU is halted at 0x44
        assert stage = 4
            report "FAIL: program did not complete all MEM[255] milestones"
            severity error;
        assert pc_out = x"44" and ir_out = x"FF"
            report "FAIL: CPU did not halt at address 0x44 with IR=0xFF"
            severity error;

        -- Verify halt holds PC and MEM[255] stable for extra cycles
        for cycle in 1 to 12 loop
            wait until rising_edge(clk);
            assert pc_out = x"44" and pos_255 = x"2A"
                report "FAIL: CPU did not remain halted"
                severity error;
        end loop;

        -- Verify reset clears PC/flags and restarts program execution
        wait until falling_edge(clk);
        reset <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        assert pc_out = x"00" and ir_out = x"00" and flag_zero = '0'
            report "FAIL: reset did not clear PC, IR, and flags"
            severity error;

        wait until falling_edge(clk);
        reset <= '0';

        for cycle in 1 to 20 loop
            wait until rising_edge(clk);
        end loop;

        assert pos_255 = x"0F"
            report "FAIL: CPU did not restart execution properly after reset"
            severity error;

        report "ALL CPU+RAM TESTS PASSED SUCCESSFULLY." severity note;
        wait;
    end process p_stim;

end architecture behavior;
