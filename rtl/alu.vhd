library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity alu is
    port (
        a      : in  std_logic_vector(15 downto 0);
        b      : in  std_logic_vector(15 downto 0);
        op     : in  std_logic_vector(2 downto 0);
        result : out std_logic_vector(15 downto 0);
        zero   : out std_logic
    );
end alu;

architecture rtl of alu is
    signal r : std_logic_vector(15 downto 0);
begin

    process (a, b, op)
    begin
        case op is
            when "000" => -- ADD
                r <= std_logic_vector(unsigned(a) + unsigned(b));
            when "001" => -- SUB
                r <= std_logic_vector(unsigned(a) - unsigned(b));
            when "010" => -- AND
                r <= a and b;
            when "011" => -- OR
                r <= a or b;
            when "100" => -- SLT (com sinal)
                if signed(a) < signed(b) then
                    r <= x"0001";
                else
                    r <= x"0000";
                end if;
            when others =>
                r <= (others => '0');
        end case;
    end process;

    result <= r;
    zero   <= '1' when r = x"0000" else '0';

end rtl;
