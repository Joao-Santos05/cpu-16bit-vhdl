library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity register_file is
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
end register_file;

architecture rtl of register_file is
    type reg_array_t is array (0 to 7) of std_logic_vector(15 downto 0);
    signal regs : reg_array_t := (others => (others => '0'));
begin

    -- Escrita sincrona na borda de subida; R0 eh protegido contra escrita
    process (clk, rst)
    begin
        if rst = '1' then
            regs <= (others => (others => '0'));
        elsif rising_edge(clk) then
            if reg_write = '1' and write_reg /= "000" then
                regs(to_integer(unsigned(write_reg))) <= write_data;
            end if;
        end if;
    end process;

    -- Leituras assincronas (R0 sempre retorna zero)
    read_data1 <= (others => '0') when read_reg1 = "000" else regs(to_integer(unsigned(read_reg1)));
    read_data2 <= (others => '0') when read_reg2 = "000" else regs(to_integer(unsigned(read_reg2)));

end rtl;
