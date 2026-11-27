library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity alu_tb is
end alu_tb;

architecture sim of alu_tb is

    component alu is
        port (
            a      : in  std_logic_vector(15 downto 0);
            b      : in  std_logic_vector(15 downto 0);
            op     : in  std_logic_vector(2 downto 0);
            result : out std_logic_vector(15 downto 0);
            zero   : out std_logic
        );
    end component;

    signal a      : std_logic_vector(15 downto 0) := (others => '0');
    signal b      : std_logic_vector(15 downto 0) := (others => '0');
    signal op     : std_logic_vector(2 downto 0)  := "000";
    signal result : std_logic_vector(15 downto 0);
    signal zero   : std_logic;

begin

    dut : alu
        port map (
            a      => a,
            b      => b,
            op     => op,
            result => result,
            zero   => zero
        );

    process
    begin
        -- ADD: 5 + 3 = 8
        op <= "000"; a <= x"0005"; b <= x"0003";
        wait for 20 ns;
        assert result = x"0008" and zero = '0' report "Erro ADD 5+3" severity error;

        -- ADD com overflow: FFFF + 1 = 0000 (zero = 1)
        op <= "000"; a <= x"FFFF"; b <= x"0001";
        wait for 20 ns;
        assert result = x"0000" and zero = '1' report "Erro ADD FFFF+1" severity error;

        -- SUB: 8 - 3 = 5
        op <= "001"; a <= x"0008"; b <= x"0003";
        wait for 20 ns;
        assert result = x"0005" and zero = '0' report "Erro SUB 8-3" severity error;

        -- SUB igual: 1234 - 1234 = 0 (zero = 1)
        op <= "001"; a <= x"1234"; b <= x"1234";
        wait for 20 ns;
        assert result = x"0000" and zero = '1' report "Erro SUB 1234-1234" severity error;

        -- AND: F0F0 and FF00 = F000
        op <= "010"; a <= x"F0F0"; b <= x"FF00";
        wait for 20 ns;
        assert result = x"F000" and zero = '0' report "Erro AND" severity error;

        -- OR: F0F0 or 0F00 = FFF0
        op <= "011"; a <= x"F0F0"; b <= x"0F00";
        wait for 20 ns;
        assert result = x"FFF0" and zero = '0' report "Erro OR" severity error;

        -- SLT com sinal: -1 (FFFF) < 1 (0001) => 1
        op <= "100"; a <= x"FFFF"; b <= x"0001";
        wait for 20 ns;
        assert result = x"0001" and zero = '0' report "Erro SLT -1 < 1" severity error;

        -- SLT com sinal: 1 < -1 => 0 (zero = 1)
        op <= "100"; a <= x"0001"; b <= x"FFFF";
        wait for 20 ns;
        assert result = x"0000" and zero = '1' report "Erro SLT 1 < -1" severity error;

        report "alu_tb finalizado." severity note;
        wait;
    end process;

end sim;
