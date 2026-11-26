library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cpu_top is
    port (
        CLOCK_50 : in  std_logic;
        KEY      : in  std_logic_vector(3 downto 0);
        SW       : in  std_logic_vector(17 downto 0);
        HEX0     : out std_logic_vector(6 downto 0);
        HEX1     : out std_logic_vector(6 downto 0);
        HEX2     : out std_logic_vector(6 downto 0);
        HEX3     : out std_logic_vector(6 downto 0);
        HEX4     : out std_logic_vector(6 downto 0);
        HEX5     : out std_logic_vector(6 downto 0);
        HEX6     : out std_logic_vector(6 downto 0);
        HEX7     : out std_logic_vector(6 downto 0);
        LEDG     : out std_logic_vector(8 downto 0);
        LEDR     : out std_logic_vector(17 downto 0)
    );
end cpu_top;

architecture rtl of cpu_top is

    -- Reset sincronizado a partir de KEY(1) (ativo baixo)
    signal rst_meta, rst : std_logic := '1';
    signal step_en       : std_logic;

    -- Sinais entre control_unit e datapath
    signal opcode        : std_logic_vector(3 downto 0);
    signal zero          : std_logic;
    signal pc_write      : std_logic;
    signal pc_src        : std_logic_vector(1 downto 0);
    signal end_src       : std_logic;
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

    -- Sinais para displays e LEDs
    signal pc         : std_logic_vector(15 downto 0);
    signal rdm        : std_logic_vector(15 downto 0);
    signal reg_ula    : std_logic_vector(15 downto 0);
    signal hex_hi     : std_logic_vector(15 downto 0);
    signal ledg_state : std_logic_vector(3 downto 0);
    signal ledr_state : std_logic_vector(13 downto 0);

begin

    -- Sincronizador de reset (KEY1 pressionado = '0' -> rst = '1')
    process (CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            rst_meta <= not KEY(1);
            rst      <= rst_meta;
        end if;
    end process;

    -- Debouncer do KEY0 gera pulso de 1 ciclo de clock para habilitar a CPU
    u_debouncer : entity work.debouncer
        port map (
            clk   => CLOCK_50,
            rst   => rst,
            btn_n => KEY(0),
            pulse => step_en
        );

    u_control : entity work.control_unit
        port map (
            clk           => CLOCK_50,
            rst           => rst,
            en            => step_en,
            opcode        => opcode,
            zero          => zero,
            pc_write      => pc_write,
            pc_src        => pc_src,
            end_src       => end_src,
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
            ledg          => ledg_state,
            ledr          => ledr_state
        );

    u_datapath : entity work.datapath
        port map (
            clk           => CLOCK_50,
            rst           => rst,
            en            => step_en,
            pc_write      => pc_write,
            pc_src        => pc_src,
            end_src       => end_src,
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
            dbg_pc        => pc,
            dbg_rdm       => rdm,
            dbg_ula       => reg_ula
        );

    -- HEX3..HEX0 exibem PC; HEX7..HEX4 exibem RDM (SW17=0) ou RegULA (SW17=1)
    hex_hi <= reg_ula when SW(17) = '1' else rdm;

    u_hex0 : entity work.hex_display port map (nibble => pc(3 downto 0),       seg => HEX0);
    u_hex1 : entity work.hex_display port map (nibble => pc(7 downto 4),       seg => HEX1);
    u_hex2 : entity work.hex_display port map (nibble => pc(11 downto 8),      seg => HEX2);
    u_hex3 : entity work.hex_display port map (nibble => pc(15 downto 12),     seg => HEX3);
    u_hex4 : entity work.hex_display port map (nibble => hex_hi(3 downto 0),   seg => HEX4);
    u_hex5 : entity work.hex_display port map (nibble => hex_hi(7 downto 4),   seg => HEX5);
    u_hex6 : entity work.hex_display port map (nibble => hex_hi(11 downto 8),  seg => HEX6);
    u_hex7 : entity work.hex_display port map (nibble => hex_hi(15 downto 12), seg => HEX7);

    -- LEDG[3:0] = codigo binario do estado; LEDR[13:0] = estado em one-hot
    LEDG <= "00000" & ledg_state;
    LEDR <= "0000" & ledr_state;

end rtl;
