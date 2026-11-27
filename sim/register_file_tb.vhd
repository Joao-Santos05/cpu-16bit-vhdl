library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity register_file_tb is
end register_file_tb;

architecture sim of register_file_tb is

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

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal reg_write  : std_logic := '0';
    signal read_reg1  : std_logic_vector(2 downto 0)  := "000";
    signal read_reg2  : std_logic_vector(2 downto 0)  := "000";
    signal write_reg  : std_logic_vector(2 downto 0)  := "000";
    signal write_data : std_logic_vector(15 downto 0) := (others => '0');
    signal read_data1 : std_logic_vector(15 downto 0);
    signal read_data2 : std_logic_vector(15 downto 0);

begin

    clk <= not clk after 10 ns;

    dut : register_file
        port map (
            clk        => clk,
            rst        => rst,
            reg_write  => reg_write,
            read_reg1  => read_reg1,
            read_reg2  => read_reg2,
            write_reg  => write_reg,
            write_data => write_data,
            read_data1 => read_data1,
            read_data2 => read_data2
        );

    process
    begin
        -- Reset inicial
        rst <= '1';
        wait for 30 ns;
        rst <= '0';
        wait until rising_edge(clk);

        -- Escreve 0x000A em R1
        reg_write  <= '1';
        write_reg  <= "001";
        write_data <= x"000A";
        wait until rising_edge(clk);

        -- Escreve 0x0014 em R2
        write_reg  <= "010";
        write_data <= x"0014";
        wait until rising_edge(clk);

        -- Tenta escrever 0xFFFF em R0 (deve ser ignorado)
        write_reg  <= "000";
        write_data <= x"FFFF";
        wait until rising_edge(clk);

        reg_write <= '0';
        wait for 5 ns;

        -- Le R1 e R2
        read_reg1 <= "001";
        read_reg2 <= "010";
        wait for 10 ns;
        assert read_data1 = x"000A" report "Erro leitura R1" severity error;
        assert read_data2 = x"0014" report "Erro leitura R2" severity error;

        -- Le R0 (deve ser 0)
        read_reg1 <= "000";
        wait for 10 ns;
        assert read_data1 = x"0000" report "Erro R0 nao eh zero" severity error;

        -- Testa escrita desabilitada (reg_write = 0) em R1
        write_reg  <= "001";
        write_data <= x"DEAD";
        reg_write  <= '0';
        wait until rising_edge(clk);
        read_reg1 <= "001";
        wait for 10 ns;
        assert read_data1 = x"000A" report "Erro escrita com reg_write=0" severity error;

        report "register_file_tb finalizado." severity note;
        wait;
    end process;

end sim;
