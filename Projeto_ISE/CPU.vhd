library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cpu is
    port (
        clk           : in  std_logic;
        reset         : in  std_logic;
        -- RAM interface
        ram_din       : out std_logic_vector(7 downto 0);
        ram_dout      : in  std_logic_vector(7 downto 0);
        ram_addr      : out std_logic_vector(7 downto 0);
        ram_we        : out std_logic;
        -- Status outputs for LCD and LEDs
        ir_out        : out std_logic_vector(7 downto 0);
        operand_out   : out std_logic_vector(7 downto 0);
        pc_out        : out std_logic_vector(7 downto 0);
        flag_zero     : out std_logic;
        flag_negative : out std_logic;
        flag_overflow : out std_logic;
        flag_equal    : out std_logic;
        flag_greater  : out std_logic;
        flag_smaller  : out std_logic
    );
end entity cpu;

architecture behavioral of cpu is
    -- ALU command constants matching alu.vhd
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

    -- General-purpose registers: 0=Ra, 1=Rb, 2=Rc, 3=Rd
    type reg_array_t is array (0 to 3) of std_logic_vector(7 downto 0);
    signal regs : reg_array_t := (others => (others => '0'));

    -- Special registers (SP starts at 254 because 255 is reserved for I/O)
    signal pc          : unsigned(7 downto 0)         := (others => '0');
    signal sp          : unsigned(7 downto 0)         := to_unsigned(254, 8);
    signal ir          : std_logic_vector(7 downto 0) := (others => '0');
    signal mar         : std_logic_vector(7 downto 0) := (others => '0');
    signal mbr         : std_logic_vector(7 downto 0) := (others => '0');
    signal operand_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal we_reg      : std_logic                    := '0';

    -- Saved ALU flags stored inside the Control Unit
    signal flag_zero_reg     : std_logic := '0';
    signal flag_negative_reg : std_logic := '0';
    signal flag_overflow_reg : std_logic := '0';
    signal flag_equal_reg    : std_logic := '0';
    signal flag_greater_reg  : std_logic := '0';
    signal flag_smaller_reg  : std_logic := '0';

    -- Control Unit FSM
    type fsm_state_t is (FETCH, DECODE, EXECUTE, WRITE);
    signal state     : fsm_state_t := FETCH;
    signal is_alu_op : std_logic   := '0';

    -- ALU interconnection wires
    signal alu_a        : std_logic_vector(7 downto 0) := (others => '0');
    signal alu_b        : std_logic_vector(7 downto 0) := (others => '0');
    signal alu_cmd      : std_logic_vector(3 downto 0) := (others => '0');
    signal alu_r        : std_logic_vector(7 downto 0);
    signal alu_zero     : std_logic;
    signal alu_negative : std_logic;
    signal alu_overflow : std_logic;
    signal alu_equal    : std_logic;
    signal alu_greater  : std_logic;
    signal alu_smaller  : std_logic;
begin

    u_alu : entity work.alu(behavioral)
        port map (
            alu_a    => alu_a,
            alu_b    => alu_b,
            cmd      => alu_cmd,
            alu_r    => alu_r,
            zero     => alu_zero,
            negative => alu_negative,
            overflow => alu_overflow,
            equal    => alu_equal,
            greater  => alu_greater,
            smaller  => alu_smaller
        );

    p_control_unit : process (clk)
        variable opcode : std_logic_vector(3 downto 0);
        variable rx_idx : integer range 0 to 3;
        variable ry_idx : integer range 0 to 3;
        variable func   : std_logic_vector(1 downto 0);
    begin
        if rising_edge(clk) then
            if reset = '1' then
                regs              <= (others => (others => '0'));
                pc                <= (others => '0');
                sp                <= to_unsigned(254, 8);
                ir                <= (others => '0');
                mar               <= (others => '0');
                mbr               <= (others => '0');
                operand_reg       <= (others => '0');
                we_reg            <= '0';
                is_alu_op         <= '0';
                alu_a             <= (others => '0');
                alu_b             <= (others => '0');
                alu_cmd           <= CMD_ADD;
                flag_zero_reg     <= '0';
                flag_negative_reg <= '0';
                flag_overflow_reg <= '0';
                flag_equal_reg    <= '0';
                flag_greater_reg  <= '0';
                flag_smaller_reg  <= '0';
                state             <= FETCH;
            else
                opcode := ir(7 downto 4);
                rx_idx := to_integer(unsigned(ir(3 downto 2)));
                ry_idx := to_integer(unsigned(ir(1 downto 0)));
                func   := ir(1 downto 0);

                case state is
                    when FETCH =>
                        -- Capture opcode already read by RAM at MAR=PC, then prefetch PC+1
                        ir     <= ram_dout;
                        mar    <= std_logic_vector(pc + 1);
                        we_reg <= '0';
                        state  <= DECODE;

                    when DECODE =>
                        is_alu_op <= '0';
                        we_reg    <= '0';

                        case opcode is
                            -- ALU two-operand instructions
                            when "0000" => -- add Rx, Ry
                                alu_a     <= regs(rx_idx);
                                alu_b     <= regs(ry_idx);
                                alu_cmd   <= CMD_ADD;
                                is_alu_op <= '1';

                            when "0001" => -- sub Rx, Ry
                                alu_a     <= regs(rx_idx);
                                alu_b     <= regs(ry_idx);
                                alu_cmd   <= CMD_SUB;
                                is_alu_op <= '1';

                            when "0010" => -- inc Rx / dec Rx
                                if func = "00" then
                                    alu_a     <= regs(rx_idx);
                                    alu_b     <= x"01";
                                    alu_cmd   <= CMD_ADD;
                                    is_alu_op <= '1';
                                elsif func = "01" then
                                    alu_a     <= regs(rx_idx);
                                    alu_b     <= x"01";
                                    alu_cmd   <= CMD_SUB;
                                    is_alu_op <= '1';
                                end if;

                            when "0011" => -- and Rx, Ry
                                alu_a     <= regs(rx_idx);
                                alu_b     <= regs(ry_idx);
                                alu_cmd   <= CMD_AND;
                                is_alu_op <= '1';

                            when "0100" => -- or Rx, Ry
                                alu_a     <= regs(rx_idx);
                                alu_b     <= regs(ry_idx);
                                alu_cmd   <= CMD_OR;
                                is_alu_op <= '1';

                            when "0101" => -- not Rx
                                if func = "00" then
                                    alu_a     <= regs(rx_idx);
                                    alu_b     <= x"00";
                                    alu_cmd   <= CMD_NOT;
                                    is_alu_op <= '1';
                                end if;

                            when "0110" => -- xor Rx, Ry
                                alu_a     <= regs(rx_idx);
                                alu_b     <= regs(ry_idx);
                                alu_cmd   <= CMD_XOR;
                                is_alu_op <= '1';

                            when "0111" => -- rol / ror / lsl / lsr
                                alu_a     <= regs(rx_idx);
                                alu_b     <= x"00";
                                is_alu_op <= '1';
                                case func is
                                    when "00"   => alu_cmd <= CMD_ROL;
                                    when "01"   => alu_cmd <= CMD_ROR;
                                    when "10"   => alu_cmd <= CMD_LSL;
                                    when others => alu_cmd <= CMD_LSR;
                                end case;

                            -- Stack and 2-byte memory instructions
                            when "1000" =>
                                case func is
                                    when "00" => -- push Rx
                                        mar <= std_logic_vector(sp);
                                        mbr <= regs(rx_idx);
                                    when "01" => -- pop Rx
                                        mar <= std_logic_vector(sp + 1);
                                    when "10" => -- st Rx, ADDR
                                        mar         <= ram_dout;
                                        mbr         <= regs(rx_idx);
                                        operand_reg <= ram_dout;
                                    when others => -- ldi Rx, IMM
                                        mbr         <= ram_dout;
                                        operand_reg <= ram_dout;
                                end case;

                            -- Indirect memory access
                            when "1001" => -- ldr Rx, [Ry]
                                mar <= regs(ry_idx);

                            when "1010" => -- str Rx, [Ry]
                                mar <= regs(ry_idx);
                                mbr <= regs(rx_idx);

                            -- Direct jump (2-byte instruction)
                            when "1100" =>
                                if func = "00" and ir(3 downto 2) = "00" then
                                    mbr         <= ram_dout;
                                    operand_reg <= ram_dout;
                                end if;

                            when others =>
                                null;
                        end case;

                        state <= EXECUTE;

                    when EXECUTE =>
                        if is_alu_op = '1' then
                            -- Commit combinational ALU output and latch all six flags
                            regs(rx_idx)      <= alu_r;
                            flag_zero_reg     <= alu_zero;
                            flag_negative_reg <= alu_negative;
                            flag_overflow_reg <= alu_overflow;
                            flag_equal_reg    <= alu_equal;
                            flag_greater_reg  <= alu_greater;
                            flag_smaller_reg  <= alu_smaller;
                            pc                <= pc + 1;
                        else
                            case opcode is
                                when "1000" =>
                                    case func is
                                        when "00" => -- push Rx
                                            we_reg <= '1';
                                            sp     <= sp - 1;
                                            pc     <= pc + 1;
                                        when "01" => -- pop Rx
                                            regs(rx_idx) <= ram_dout;
                                            sp           <= sp + 1;
                                            pc           <= pc + 1;
                                        when "10" => -- st Rx, ADDR
                                            we_reg <= '1';
                                            pc     <= pc + 2;
                                        when others => -- ldi Rx, IMM
                                            regs(rx_idx) <= mbr;
                                            pc           <= pc + 2;
                                    end case;

                                when "1001" => -- ldr Rx, [Ry]
                                    regs(rx_idx) <= ram_dout;
                                    pc           <= pc + 1;

                                when "1010" => -- str Rx, [Ry]
                                    we_reg <= '1';
                                    pc     <= pc + 1;

                                when "1011" => -- mov Rx, Ry
                                    regs(rx_idx) <= regs(ry_idx);
                                    pc           <= pc + 1;

                                when "1100" => -- jmp / jmpr / bz / bnz
                                    case func is
                                        when "00" =>
                                            if ir(3 downto 2) = "00" then
                                                pc <= unsigned(mbr);
                                            else
                                                pc <= pc + 1; -- Unused opcode acts as nop
                                            end if;
                                        when "01" => -- jmpr Rx
                                            pc <= unsigned(regs(rx_idx));
                                        when "10" => -- bz Rx
                                            if flag_zero_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when others => -- bnz Rx
                                            if flag_zero_reg = '0' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                    end case;

                                when "1101" => -- bcs / bcc / beq / bneq
                                    case func is
                                        when "00" => -- bcs Rx
                                            if flag_overflow_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when "01" => -- bcc Rx
                                            if flag_overflow_reg = '0' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when "10" => -- beq Rx
                                            if flag_equal_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when others => -- bneq Rx
                                            if flag_equal_reg = '0' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                    end case;

                                when "1110" => -- bgt / blt / bneg
                                    case func is
                                        when "00" => -- bgt Rx
                                            if flag_greater_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when "01" => -- blt Rx
                                            if flag_smaller_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when "10" => -- bneg Rx
                                            if flag_negative_reg = '1' then
                                                pc <= unsigned(regs(rx_idx));
                                            else
                                                pc <= pc + 1;
                                            end if;
                                        when others => -- Unused opcode acts as nop
                                            pc <= pc + 1;
                                    end case;

                                when "1111" => -- nop / halt / unused
                                    if ir = x"FF" then
                                        pc <= pc; -- halt freezes execution
                                    else
                                        pc <= pc + 1;
                                    end if;

                                when others => -- Unused ALU opcodes fall through here as nop
                                    pc <= pc + 1;
                            end case;
                        end if;

                        state <= WRITE;

                    when WRITE =>
                        -- Finish any RAM write from EXECUTE and set MAR to the next instruction
                        we_reg <= '0';
                        mar    <= std_logic_vector(pc);
                        state  <= FETCH;

                    when others =>
                        state <= FETCH;
                end case;
            end if;
        end if;
    end process p_control_unit;

    ram_addr      <= mar;
    ram_din       <= mbr;
    ram_we        <= we_reg;
    ir_out        <= ir;
    operand_out   <= operand_reg;
    pc_out        <= std_logic_vector(pc);
    flag_zero     <= flag_zero_reg;
    flag_negative <= flag_negative_reg;
    flag_overflow <= flag_overflow_reg;
    flag_equal    <= flag_equal_reg;
    flag_greater  <= flag_greater_reg;
    flag_smaller  <= flag_smaller_reg;

end architecture behavioral;
