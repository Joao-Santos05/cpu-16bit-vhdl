library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity datapath is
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
end datapath;

architecture rtl of datapath is

    component register_file is
        port (
            clk        : in  std_logic;
            rst        : in  std_logic;
            reg_write  : in  std_logic;
            read_reg1  : in  std_logic_vector(2 downto 0);
            read_reg2  : in  std_logic_vector(2 downto 0);
            write_reg  : in  std_logic_vector(2 downto 0);
            write_data : in  std_logic_vector(15 downto 0);
            read_data1 : out std_logic_vector(15 downto 0);
            read_data2 : out std_logic_vector(15 downto 0)
        );
    end component;

    component alu is
        port (
            a      : in  std_logic_vector(15 downto 0);
            b      : in  std_logic_vector(15 downto 0);
            op     : in  std_logic_vector(2 downto 0);
            result : out std_logic_vector(15 downto 0);
            zero   : out std_logic
        );
    end component;

    -- Memoria RAM unificada (256 x 16 bits)
    type ram_type is array (0 to 255) of std_logic_vector(15 downto 0);
    signal ram   : ram_type;
    signal ram_q : std_logic_vector(15 downto 0) := (others => '0');
    signal rdm   : std_logic_vector(15 downto 0) := (others => '0');

    attribute ram_init_file : string;
    attribute ram_init_file of ram : signal is "programa_teste.mif";

    -- Registradores internos do caminho de dados
    signal pc      : std_logic_vector(15 downto 0) := (others => '0');
    signal ir      : std_logic_vector(15 downto 0) := (others => '0');
    signal reg_a   : std_logic_vector(15 downto 0) := (others => '0');
    signal reg_b   : std_logic_vector(15 downto 0) := (others => '0');
    signal reg_ula : std_logic_vector(15 downto 0) := (others => '0');

    -- Sinais combinacionais
    signal mem_addr   : std_logic_vector(7 downto 0);
    signal pc_inc     : std_logic_vector(15 downto 0);
    signal pc_br      : std_logic_vector(15 downto 0);
    signal pc_jmp     : std_logic_vector(15 downto 0);
    signal pc_next    : std_logic_vector(15 downto 0);
    signal imm_ext    : std_logic_vector(15 downto 0);
    signal rs2_addr   : std_logic_vector(2 downto 0);
    signal wb_data    : std_logic_vector(15 downto 0);
    signal rf_data1   : std_logic_vector(15 downto 0);
    signal rf_data2   : std_logic_vector(15 downto 0);
    signal rf_we      : std_logic;
    signal alu_b      : std_logic_vector(15 downto 0);
    signal alu_result : std_logic_vector(15 downto 0);

begin

    -- Registradores sequenciais do datapath (borda de subida, habilitados por en)
    process (clk, rst)
    begin
        if rst = '1' then
            pc      <= (others => '0');
            ir      <= (others => '0');
            rdm     <= (others => '0');
            reg_a   <= (others => '0');
            reg_b   <= (others => '0');
            reg_ula <= (others => '0');
        elsif rising_edge(clk) then
            if en = '1' then
                if pc_write = '1' then
                    pc <= pc_next;
                end if;
                if ir_write = '1' then
                    ir <= ram_q;
                end if;
                if rdm_write = '1' then
                    if rdm_src = '1' then
                        rdm <= reg_b;
                    else
                        rdm <= ram_q;
                    end if;
                end if;
                if rega_write = '1' then
                    reg_a <= rf_data1;
                end if;
                if regb_write = '1' then
                    reg_b <= rf_data2;
                end if;
                if alu_out_write = '1' then
                    reg_ula <= alu_result;
                end if;
            end if;
        end if;
    end process;

    -- O bloco sincrono da RAM ja registra o endereco na entrada,
    -- fazendo o papel do REM sem adicionar 1 ciclo extra de latencia.
    mem_addr <= reg_ula(7 downto 0) when end_src = '1' else pc(7 downto 0);

    -- Memoria RAM unificada (sem reset, apenas borda de subida com en = '1')
    process (clk)
    begin
        if rising_edge(clk) then
            if en = '1' then
                if mem_write = '1' then
                    ram(to_integer(unsigned(mem_addr))) <= rdm;
                end if;
                ram_q <= ram(to_integer(unsigned(mem_addr)));
            end if;
        end if;
    end process;

    -- Extensao de sinal de 6 para 16 bits
    imm_ext <= (15 downto 6 => ir(5)) & ir(5 downto 0);

    -- Somadores e MUX do PC
    pc_inc <= std_logic_vector(unsigned(pc) + 1);
    pc_br  <= std_logic_vector(unsigned(pc) + unsigned(imm_ext));
    pc_jmp <= "0000" & ir(11 downto 0);

    with pc_src select pc_next <=
        pc_inc when "00",
        pc_br  when "01",
        pc_jmp when "10",
        pc_inc when others;

    -- Banco de registradores
    rs2_addr <= ir(11 downto 9) when reg_src2 = '1' else ir(5 downto 3);
    wb_data  <= ram_q when mem_to_reg = '1' else reg_ula;
    rf_we    <= en and reg_write;

    u_regfile : register_file
        port map (
            clk        => clk,
            rst        => rst,
            reg_write  => rf_we,
            read_reg1  => ir(8 downto 6),
            read_reg2  => rs2_addr,
            write_reg  => ir(11 downto 9),
            write_data => wb_data,
            read_data1 => rf_data1,
            read_data2 => rf_data2
        );

    -- ULA e MUX da entrada B
    alu_b <= imm_ext when alu_src_b = '1' else reg_b;

    u_alu : alu
        port map (
            a      => reg_a,
            b      => alu_b,
            op     => alu_op,
            result => alu_result,
            zero   => zero
        );

    -- Saidas de controle e depuracao
    opcode  <= ir(15 downto 12);
    dbg_pc  <= pc;
    dbg_rdm <= rdm;
    dbg_ula <= reg_ula;

end rtl;
