library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity clk_div is
    generic (
        -- 50 MHz / (2 * 12_500_000) = 2 Hz (4 CPU states = 2.0 s per instruction)
        HALF_PERIOD_TICKS : positive := 12_500_000
    );
    port (
        clk_in  : in  std_logic;
        clk_out : out std_logic
    );
end entity clk_div;

architecture behavioral of clk_div is
    signal counter     : natural range 0 to HALF_PERIOD_TICKS - 1 := 0;
    signal clk_out_reg : std_logic := '0';
begin

    p_div : process (clk_in)
    begin
        if rising_edge(clk_in) then
            if counter = HALF_PERIOD_TICKS - 1 then
                counter     <= 0;
                clk_out_reg <= not clk_out_reg;
            else
                counter <= counter + 1;
            end if;
        end if;
    end process p_div;

    clk_out <= clk_out_reg;

end architecture behavioral;
