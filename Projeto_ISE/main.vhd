library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity main is
    generic (
        CLK_DIV_HALF_TICKS : positive := 12_500_000; -- 500_000 para o teste final
        LCD_SIM_MODE       : boolean  := false
    );
    port (
        clk    : in  std_logic;
        reset  : in  std_logic;
        led    : out std_logic_vector(7 downto 0);
        sf_ce0 : out std_logic;
        sf_d   : out std_logic_vector(11 downto 8);
        lcd_e  : out std_logic;
        lcd_rs : out std_logic;
        lcd_rw : out std_logic
    );
end entity main;

architecture behavioral of main is
    signal clk_cpu       : std_logic;
    signal ram_din       : std_logic_vector(7 downto 0);
    signal ram_dout      : std_logic_vector(7 downto 0);
    signal ram_addr      : std_logic_vector(7 downto 0);
    signal ram_we        : std_logic;
    signal pos_255       : std_logic_vector(7 downto 0);
    signal ir_cur        : std_logic_vector(7 downto 0);
    signal operand_cur   : std_logic_vector(7 downto 0);
    signal pc_cur        : std_logic_vector(7 downto 0);
    signal flag_zero     : std_logic;
    signal flag_negative : std_logic;
    signal flag_overflow : std_logic;
    signal flag_equal    : std_logic;
    signal flag_greater  : std_logic;
    signal flag_smaller  : std_logic;
begin

    u_clk_div : entity work.clk_div(behavioral)
        generic map (
            HALF_PERIOD_TICKS => CLK_DIV_HALF_TICKS
        )
        port map (
            clk_in  => clk,
            clk_out => clk_cpu
        );

    u_cpu : entity work.cpu(behavioral)
        port map (
            clk           => clk_cpu,
            reset         => reset,
            ram_din       => ram_din,
            ram_dout      => ram_dout,
            ram_addr      => ram_addr,
            ram_we        => ram_we,
            ir_out        => ir_cur,
            operand_out   => operand_cur,
            pc_out        => pc_cur,
            flag_zero     => flag_zero,
            flag_negative => flag_negative,
            flag_overflow => flag_overflow,
            flag_equal    => flag_equal,
            flag_greater  => flag_greater,
            flag_smaller  => flag_smaller
        );

    u_memory : entity work.RAM_8x256(rtl)
        port map (
            CLK     => clk_cpu,
            DIN     => ram_din,
            ADDR    => ram_addr,
            WE      => ram_we,
            DOUT    => ram_dout,
            POS_255 => pos_255
        );

    u_lcd : entity work.lcd_ctrl(behavioral)
        generic map (
            SIM_MODE => LCD_SIM_MODE
        )
        port map (
            clk        => clk,
            ir_in      => ir_cur,
            operand_in => operand_cur,
            pos_255_in => pos_255,
            sf_ce0     => sf_ce0,
            sf_d       => sf_d,
            lcd_e      => lcd_e,
            lcd_rs     => lcd_rs,
            lcd_rw     => lcd_rw
        );

    -- Text specification (LD7..LD0): CLOCK, Z, N, OVF, EQ, GT, SM, unused LD0
    -- Photo alternative (LD7..LD0): clk_cpu & '0' & flag_zero & flag_negative & flag_overflow & flag_equal & flag_greater & flag_smaller
    led <= clk_cpu & flag_zero & flag_negative & flag_overflow & flag_equal & flag_greater & flag_smaller & '0';

end architecture behavioral;
