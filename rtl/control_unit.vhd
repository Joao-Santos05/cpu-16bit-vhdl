library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity control_unit is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        en            : in  std_logic;
        opcode        : in  std_logic_vector(3 downto 0);
        zero          : in  std_logic;
        pc_write      : out std_logic;
        pc_src        : out std_logic_vector(1 downto 0);
        end_src       : out std_logic;
        rdm_src       : out std_logic;
        rdm_write     : out std_logic;
        ir_write      : out std_logic;
        rega_write    : out std_logic;
        regb_write    : out std_logic;
        reg_src2      : out std_logic;
        alu_src_b     : out std_logic;
        alu_op        : out std_logic_vector(2 downto 0);
        alu_out_write : out std_logic;
        reg_write     : out std_logic;
        mem_to_reg    : out std_logic;
        mem_write     : out std_logic;
        ledg          : out std_logic_vector(3 downto 0);
        ledr          : out std_logic_vector(13 downto 0)
    );
end control_unit;

architecture rtl of control_unit is

    type estado_t is (
        S_FETCH,
        S_WAIT_MEM,
        S_DECODE,
        S_EXEC_R,
        S_WRITE_R,
        S_EXEC_ADDI,
        S_EXEC_LD_ADDR,
        S_EXEC_LD_MEM,
        S_EXEC_LD_WB,
        S_EXEC_ST_ADDR,
        S_EXEC_ST_MEM,
        S_EXEC_BEQ,
        S_EXEC_BNE,
        S_EXEC_JMP
    );

    signal estado, prox_estado : estado_t;

begin

    -- Registrador de estado (avanca apenas quando en = '1')
    process (clk, rst)
    begin
        if rst = '1' then
            estado <= S_FETCH;
        elsif rising_edge(clk) then
            if en = '1' then
                estado <= prox_estado;
            end if;
        end if;
    end process;

    -- Logica combinacional de proximo estado e sinais de controle
    process (estado, opcode, zero)
    begin
        prox_estado   <= S_FETCH;
        pc_write      <= '0';
        pc_src        <= "00";
        end_src       <= '0';
        rdm_src       <= '0';
        rdm_write     <= '0';
        ir_write      <= '0';
        rega_write    <= '0';
        regb_write    <= '0';
        alu_src_b     <= '0';
        alu_op        <= "000";
        alu_out_write <= '0';
        reg_write     <= '0';
        mem_to_reg    <= '0';
        mem_write     <= '0';
        ledg          <= "0000";
        ledr          <= (others => '0');

        case estado is
            when S_FETCH =>
                -- Busca instrucao na RAM (end_src=0 -> PC) e incrementa PC <= PC + 1
                end_src     <= '0';
                pc_src      <= "00";
                pc_write    <= '1';
                ledg        <= "0000";
                ledr        <= "00000000000001";
                prox_estado <= S_WAIT_MEM;

            when S_WAIT_MEM =>
                -- Captura a instrucao buscada em IR e RDM
                ir_write    <= '1';
                rdm_src     <= '0';
                rdm_write   <= '1';
                ledg        <= "0001";
                ledr        <= "00000000000010";
                prox_estado <= S_DECODE;

            when S_DECODE =>
                -- Le registradores do banco para RegA e RegB
                rega_write  <= '1';
                regb_write  <= '1';
                ledg        <= "0010";
                ledr        <= "00000000000100";
                case opcode is
                    when "0000" | "0001" | "0010" | "0011" | "0100" => -- ADD, SUB, AND, OR, SLT
                        prox_estado <= S_EXEC_R;
                    when "0101" => -- ADDI
                        prox_estado <= S_EXEC_ADDI;
                    when "0110" => -- LD
                        prox_estado <= S_EXEC_LD_ADDR;
                    when "0111" => -- ST
                        prox_estado <= S_EXEC_ST_ADDR;
                    when "1000" => -- BEQ
                        prox_estado <= S_EXEC_BEQ;
                    when "1001" => -- BNE
                        prox_estado <= S_EXEC_BNE;
                    when "1010" => -- JMP
                        prox_estado <= S_EXEC_JMP;
                    when others => -- Opcode invalido tratado como NOP
                        prox_estado <= S_FETCH;
                end case;

            when S_EXEC_R =>
                alu_src_b     <= '0';
                alu_out_write <= '1';
                case opcode is
                    when "0001" => alu_op <= "001"; -- SUB
                    when "0010" => alu_op <= "010"; -- AND
                    when "0011" => alu_op <= "011"; -- OR
                    when "0100" => alu_op <= "100"; -- SLT
                    when others => alu_op <= "000"; -- ADD
                end case;
                ledg        <= "0011";
                ledr        <= "00000000001000";
                prox_estado <= S_WRITE_R;

            when S_WRITE_R =>
                mem_to_reg  <= '0'; -- RegULA
                reg_write   <= '1';
                ledg        <= "0100";
                ledr        <= "00000000010000";
                prox_estado <= S_FETCH;

            when S_EXEC_ADDI =>
                alu_src_b     <= '1'; -- Imediato
                alu_op        <= "000"; -- ADD
                alu_out_write <= '1';
                ledg          <= "0101";
                ledr          <= "00000000100000";
                prox_estado   <= S_WRITE_R;

            when S_EXEC_LD_ADDR =>
                alu_src_b     <= '1'; -- Imediato
                alu_op        <= "000"; -- ADD
                alu_out_write <= '1';
                ledg          <= "0110";
                ledr          <= "00000001000000";
                prox_estado   <= S_EXEC_LD_MEM;

            when S_EXEC_LD_MEM =>
                -- end_src=1 -> endereco da RAM vem de RegULA; atualiza ram_q na borda
                end_src     <= '1';
                ledg        <= "0111";
                ledr        <= "00000010000000";
                prox_estado <= S_EXEC_LD_WB;

            when S_EXEC_LD_WB =>
                -- Grava dado lido no registrador destino e mantem visivel em RDM
                mem_to_reg  <= '1';
                reg_write   <= '1';
                rdm_src     <= '0';
                rdm_write   <= '1';
                ledg        <= "1000";
                ledr        <= "00000100000000";
                prox_estado <= S_FETCH;

            when S_EXEC_ST_ADDR =>
                -- Calcula endereco em RegULA e carrega RegB em RDM
                alu_src_b     <= '1'; -- Imediato
                alu_op        <= "000"; -- ADD
                alu_out_write <= '1';
                rdm_src       <= '1';
                rdm_write     <= '1';
                ledg          <= "1001";
                ledr          <= "00001000000000";
                prox_estado   <= S_EXEC_ST_MEM;

            when S_EXEC_ST_MEM =>
                -- end_src=1 -> endereco vem de RegULA; grava RDM na RAM
                end_src     <= '1';
                mem_write   <= '1';
                ledg        <= "1010";
                ledr        <= "00010000000000";
                prox_estado <= S_FETCH;

            when S_EXEC_BEQ =>
                alu_src_b   <= '0';
                alu_op      <= "001"; -- SUB para comparar RegA e RegB
                pc_src      <= "01";  -- PC + imm
                pc_write    <= zero;
                ledg        <= "1011";
                ledr        <= "00100000000000";
                prox_estado <= S_FETCH;

            when S_EXEC_BNE =>
                alu_src_b   <= '0';
                alu_op      <= "001"; -- SUB para comparar RegA e RegB
                pc_src      <= "01";  -- PC + imm
                pc_write    <= not zero;
                ledg        <= "1100";
                ledr        <= "01000000000000";
                prox_estado <= S_FETCH;

            when S_EXEC_JMP =>
                pc_src      <= "10"; -- "0000" & addr
                pc_write    <= '1';
                ledg        <= "1101";
                ledr        <= "10000000000000";
                prox_estado <= S_FETCH;
        end case;
    end process;

    -- Segundo registrador lido do banco: Ri para ST (0111), BEQ (1000) e BNE (1001); Rk nos demais
    reg_src2 <= '1' when (opcode = "0111" or opcode = "1000" or opcode = "1001") else '0';

end rtl;
