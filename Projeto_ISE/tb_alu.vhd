library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_alu is
end entity tb_alu;

architecture behavior of tb_alu is
    signal alu_a    : std_logic_vector(7 downto 0) := (others => '0');
    signal alu_b    : std_logic_vector(7 downto 0) := (others => '0');
    signal cmd      : std_logic_vector(3 downto 0) := (others => '0');
    signal alu_r    : std_logic_vector(7 downto 0);
    signal zero     : std_logic;
    signal negative : std_logic;
    signal overflow : std_logic;
    signal equal    : std_logic;
    signal greater  : std_logic;
    signal smaller  : std_logic;

    constant CMD_ADD : std_logic_vector(3 downto 0) := "0000";
    constant CMD_SUB : std_logic_vector(3 downto 0) := "0001";
    constant CMD_AND : std_logic_vector(3 downto 0) := "0010";
    constant CMD_OR  : std_logic_vector(3 downto 0) := "0011";
    constant CMD_NOT : std_logic_vector(3 downto 0) := "0100";
    constant CMD_XOR : std_logic_vector(3 downto 0) := "0101";
    constant CMD_ROL : std_logic_vector(3 downto 0) := "0110";
    constant CMD_ROR : std_logic_vector(3 downto 0) := "0111";
    constant CMD_LSL : std_logic_vector(3 downto 0) := "1000";
    constant CMD_LSR : std_logic_vector(3 downto 0) := "1001";
begin

    uut : entity work.alu(behavioral)
        port map (
            alu_a    => alu_a,
            alu_b    => alu_b,
            cmd      => cmd,
            alu_r    => alu_r,
            zero     => zero,
            negative => negative,
            overflow => overflow,
            equal    => equal,
            greater  => greater,
            smaller  => smaller
        );

    p_stim : process
        procedure check_case (
            constant test_name : in string;
            constant in_a      : in std_logic_vector(7 downto 0);
            constant in_b      : in std_logic_vector(7 downto 0);
            constant in_cmd    : in std_logic_vector(3 downto 0);
            constant exp_r     : in std_logic_vector(7 downto 0);
            constant exp_z     : in std_logic;
            constant exp_n     : in std_logic;
            constant exp_ovf   : in std_logic;
            constant exp_eq    : in std_logic;
            constant exp_gt    : in std_logic;
            constant exp_sm    : in std_logic
        ) is
        begin
            alu_a <= in_a;
            alu_b <= in_b;
            cmd   <= in_cmd;
            wait for 10 ns;

            assert alu_r = exp_r
                report "FAIL [" & test_name & "]: unexpected alu_r" severity error;
            assert zero = exp_z
                report "FAIL [" & test_name & "]: unexpected zero flag" severity error;
            assert negative = exp_n
                report "FAIL [" & test_name & "]: unexpected negative flag" severity error;
            assert overflow = exp_ovf
                report "FAIL [" & test_name & "]: unexpected overflow flag" severity error;
            assert equal = exp_eq
                report "FAIL [" & test_name & "]: unexpected equal flag" severity error;
            assert greater = exp_gt
                report "FAIL [" & test_name & "]: unexpected greater flag" severity error;
            assert smaller = exp_sm
                report "FAIL [" & test_name & "]: unexpected smaller flag" severity error;
        end procedure check_case;
    begin
        -- ADD and INC cases (Z, N, OVF, EQ, GT, SM)
        check_case("ADD normal 10+5",       x"0A", x"05", CMD_ADD, x"0F", '0', '0', '0', '0', '1', '0');
        check_case("ADD carry 200+100",     x"C8", x"64", CMD_ADD, x"2C", '0', '0', '1', '0', '1', '0');
        check_case("INC wrap 255+1",        x"FF", x"01", CMD_ADD, x"00", '1', '0', '1', '0', '1', '0');
        check_case("ADD equal 10+10",       x"0A", x"0A", CMD_ADD, x"14", '0', '0', '0', '1', '0', '0');

        -- SUB and DEC cases
        check_case("SUB normal 5-3",        x"05", x"03", CMD_SUB, x"02", '0', '0', '0', '0', '1', '0');
        check_case("SUB borrow 3-5",        x"03", x"05", CMD_SUB, x"FE", '0', '1', '1', '0', '0', '1');
        check_case("SUB zero 42-42",        x"2A", x"2A", CMD_SUB, x"00", '1', '0', '0', '1', '0', '0');
        check_case("DEC wrap 0-1",          x"00", x"01", CMD_SUB, x"FF", '0', '1', '1', '0', '0', '1');
        check_case("SUB unsigned 200-10",   x"C8", x"0A", CMD_SUB, x"BE", '0', '1', '0', '0', '1', '0');

        -- Bitwise logic cases
        check_case("AND zero result",       x"F0", x"0F", CMD_AND, x"00", '1', '0', '0', '0', '1', '0');
        check_case("AND mask",              x"AA", x"0F", CMD_AND, x"0A", '0', '0', '0', '0', '1', '0');
        check_case("OR all ones",           x"F0", x"0F", CMD_OR,  x"FF", '0', '1', '0', '0', '1', '0');
        check_case("NOT 0xAA",              x"AA", x"00", CMD_NOT, x"55", '0', '0', '0', '0', '1', '0');
        check_case("NOT 0xFF -> 0",         x"FF", x"00", CMD_NOT, x"00", '1', '0', '0', '0', '1', '0');
        check_case("XOR equal -> 0",        x"AA", x"AA", CMD_XOR, x"00", '1', '0', '0', '1', '0', '0');

        -- Rotate and shift cases (ALU_B = 0x00 per ISA specification)
        check_case("ROL MSB=1",             x"81", x"00", CMD_ROL, x"03", '0', '0', '1', '0', '1', '0');
        check_case("ROL MSB=0 -> NEG",      x"40", x"00", CMD_ROL, x"80", '0', '1', '0', '0', '1', '0');
        check_case("ROR LSB=1 -> NEG",      x"81", x"00", CMD_ROR, x"C0", '0', '1', '1', '0', '1', '0');
        check_case("ROR LSB=0",             x"02", x"00", CMD_ROR, x"01", '0', '0', '0', '0', '1', '0');
        check_case("LSL MSB=1",             x"81", x"00", CMD_LSL, x"02", '0', '0', '1', '0', '1', '0');
        check_case("LSL 0x80 -> 0",         x"80", x"00", CMD_LSL, x"00", '1', '0', '1', '0', '1', '0');
        check_case("LSR LSB=1",             x"81", x"00", CMD_LSR, x"40", '0', '0', '1', '0', '1', '0');
        check_case("LSR 0x01 -> 0",         x"01", x"00", CMD_LSR, x"00", '1', '0', '1', '0', '1', '0');

        -- Defensive default case for unused CMD values
        check_case("Invalid CMD default",   x"00", x"00", "1111",  x"00", '1', '0', '0', '1', '0', '0');

        report "ALL ALU TESTS PASSED SUCCESSFULLY." severity note;
        wait;
    end process p_stim;

end architecture behavior;
