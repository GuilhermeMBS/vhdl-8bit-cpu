library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity alu is
    port (
        alu_a    : in  std_logic_vector(7 downto 0);
        alu_b    : in  std_logic_vector(7 downto 0);
        cmd      : in  std_logic_vector(3 downto 0);
        alu_r    : out std_logic_vector(7 downto 0);
        zero     : out std_logic;
        negative : out std_logic;
        overflow : out std_logic;
        equal    : out std_logic;
        greater  : out std_logic;
        smaller  : out std_logic
    );
end entity alu;

architecture behavioral of alu is
    -- Internal ALU operation codes shared by convention with the Control Unit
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

    -- Purely combinational process (no clock)
    p_alu_comb : process (alu_a, alu_b, cmd)
        variable a_ext     : unsigned(8 downto 0);
        variable b_ext     : unsigned(8 downto 0);
        variable arith_res : unsigned(8 downto 0);
        variable res_v     : std_logic_vector(7 downto 0);
        variable ovf_v     : std_logic;
    begin
        -- Default assignments prevent unintended latch inference
        a_ext     := '0' & unsigned(alu_a);
        b_ext     := '0' & unsigned(alu_b);
        arith_res := (others => '0');
        res_v     := (others => '0');
        ovf_v     := '0';

        case cmd is
            when CMD_ADD =>
                arith_res := a_ext + b_ext;
                res_v     := std_logic_vector(arith_res(7 downto 0));
                ovf_v     := arith_res(8); -- Carry-out of bit 7

            when CMD_SUB =>
                arith_res := a_ext - b_ext;
                res_v     := std_logic_vector(arith_res(7 downto 0));
                ovf_v     := arith_res(8); -- Borrow when A < B (unsigned)

            when CMD_AND =>
                res_v := alu_a and alu_b;
                ovf_v := '0';

            when CMD_OR =>
                res_v := alu_a or alu_b;
                ovf_v := '0';

            when CMD_NOT =>
                res_v := not alu_a;
                ovf_v := '0';

            when CMD_XOR =>
                res_v := alu_a xor alu_b;
                ovf_v := '0';

            when CMD_ROL =>
                res_v := alu_a(6 downto 0) & alu_a(7);
                ovf_v := alu_a(7); -- Bit shifted out on the left

            when CMD_ROR =>
                res_v := alu_a(0) & alu_a(7 downto 1);
                ovf_v := alu_a(0); -- Bit shifted out on the right

            when CMD_LSL =>
                res_v := alu_a(6 downto 0) & '0';
                ovf_v := alu_a(7); -- Bit shifted out on the left

            when CMD_LSR =>
                res_v := '0' & alu_a(7 downto 1);
                ovf_v := alu_a(0); -- Bit shifted out on the right

            when others =>
                res_v := (others => '0');
                ovf_v := '0';
        end case;

        alu_r    <= res_v;
        overflow <= ovf_v;
        negative <= res_v(7);

        if res_v = x"00" then
            zero <= '1';
        else
            zero <= '0';
        end if;

        -- Relational flags always compare ALU_A and ALU_B as unsigned values
        if unsigned(alu_a) = unsigned(alu_b) then
            equal <= '1';
        else
            equal <= '0';
        end if;

        if unsigned(alu_a) > unsigned(alu_b) then
            greater <= '1';
        else
            greater <= '0';
        end if;

        if unsigned(alu_a) < unsigned(alu_b) then
            smaller <= '1';
        else
            smaller <= '0';
        end if;
    end process p_alu_comb;

end architecture behavioral;
