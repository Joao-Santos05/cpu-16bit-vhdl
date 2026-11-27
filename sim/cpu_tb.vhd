library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Testbench da CPU completa em VHDL-93.
-- A memoria RAM (u_datapath/ram) eh carregada pelo script sim/cpu_tb.do
-- com o comando "mem load -i ../mif/programa_teste.mif -format mti /cpu_tb/u_datapath/ram".
--
-- Na janela Wave do ModelSim, inspecione:
--   * /cpu_tb/dbg_pc                    -> Contador de programa (PC)
--   * /cpu_tb/dbg_rdm                   -> Registrador de dados da memoria (RDM)
--   * /cpu_tb/dbg_ula                   -> Saida registrada da ULA (RegULA)
--   * /cpu_tb/u_datapath/u_regfile/regs -> Conteudo dos registradores R0 a R7

entity cpu_tb is
end cpu_tb;

architecture sim of cpu_tb is

    component control_unit is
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
    end component;

    component datapath is
        port (
            clk           : in  std_logic;
            rst           : in  std_logic;
            en            : in  std_logic;
            pc_write      : in  std_logic;
            pc_src        : in  std_logic_vector(1 downto 0);
            end_src       : in  std_logic;
            rdm_src       : in  std_logic;
            rdm_write     : in  std_logic;
            ir_write      : in  std_logic;
            rega_write    : in  std_logic;
            regb_write    : in  std_logic;
            reg_src2      : in  std_logic;
            alu_src_b     : in  std_logic;
            alu_op        : in  std_logic_vector(2 downto 0);
            alu_out_write : in  std_logic;
            reg_write     : in  std_logic;
            mem_to_reg    : in  std_logic;
            mem_write     : in  std_logic;
            opcode        : out std_logic_vector(3 downto 0);
            zero          : out std_logic;
            dbg_pc        : out std_logic_vector(15 downto 0);
            dbg_rdm       : out std_logic_vector(15 downto 0);
            dbg_ula       : out std_logic_vector(15 downto 0)
        );
    end component;

    signal clk : std_logic := '0';
    signal rst : std_logic := '1';
    signal en  : std_logic := '1';

    -- Sinais entre control_unit e datapath
    signal opcode        : std_logic_vector(3 downto 0);
    signal zero          : std_logic;
    signal pc_write      : std_logic;
    signal pc_src        : std_logic_vector(1 downto 0);
    signal end_src       : std_logic;
    signal rdm_src       : std_logic;
    signal rdm_write     : std_logic;
    signal ir_write      : std_logic;
    signal rega_write    : std_logic;
    signal regb_write    : std_logic;
    signal reg_src2      : std_logic;
    signal alu_src_b     : std_logic;
    signal alu_op        : std_logic_vector(2 downto 0);
    signal alu_out_write : std_logic;
    signal reg_write     : std_logic;
    signal mem_to_reg    : std_logic;
    signal mem_write     : std_logic;

    -- Sinais de observacao na simulacao
    signal dbg_pc  : std_logic_vector(15 downto 0);
    signal dbg_rdm : std_logic_vector(15 downto 0);
    signal dbg_ula : std_logic_vector(15 downto 0);
    signal ledg    : std_logic_vector(3 downto 0);
    signal ledr    : std_logic_vector(13 downto 0);

begin

    clk <= not clk after 10 ns;

    u_control : control_unit
        port map (
            clk           => clk,
            rst           => rst,
            en            => en,
            opcode        => opcode,
            zero          => zero,
            pc_write      => pc_write,
            pc_src        => pc_src,
            end_src       => end_src,
            rdm_src       => rdm_src,
            rdm_write     => rdm_write,
            ir_write      => ir_write,
            rega_write    => rega_write,
            regb_write    => regb_write,
            reg_src2      => reg_src2,
            alu_src_b     => alu_src_b,
            alu_op        => alu_op,
            alu_out_write => alu_out_write,
            reg_write     => reg_write,
            mem_to_reg    => mem_to_reg,
            mem_write     => mem_write,
            ledg          => ledg,
            ledr          => ledr
        );

    u_datapath : datapath
        port map (
            clk           => clk,
            rst           => rst,
            en            => en,
            pc_write      => pc_write,
            pc_src        => pc_src,
            end_src       => end_src,
            rdm_src       => rdm_src,
            rdm_write     => rdm_write,
            ir_write      => ir_write,
            rega_write    => rega_write,
            regb_write    => regb_write,
            reg_src2      => reg_src2,
            alu_src_b     => alu_src_b,
            alu_op        => alu_op,
            alu_out_write => alu_out_write,
            reg_write     => reg_write,
            mem_to_reg    => mem_to_reg,
            mem_write     => mem_write,
            opcode        => opcode,
            zero          => zero,
            dbg_pc        => dbg_pc,
            dbg_rdm       => dbg_rdm,
            dbg_ula       => dbg_ula
        );

    process
    begin
        -- Aplica reset por 2 ciclos e mantem en = '1' para execucao continua
        rst <= '1';
        en  <= '1';
        wait for 40 ns;
        rst <= '0';

        -- Aguarda tempo suficiente para executar programa_teste (36 ciclos = 720 ns)
        wait for 1000 ns;
        report "cpu_tb finalizado. Verifique as formas de onda." severity note;
        wait;
    end process;

end sim;
