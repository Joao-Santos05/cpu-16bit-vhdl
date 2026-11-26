library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Sincronizador de 2 flip-flops + contador para gerar pulso de 1 ciclo ao apertar KEY0 (ativo baixo)
entity debouncer is
    port (
        clk   : in  std_logic;
        rst   : in  std_logic;
        btn_n : in  std_logic;
        pulse : out std_logic
    );
end debouncer;

architecture rtl of debouncer is
    constant STABLE_CYCLES : integer := 500000; -- 10 ms em 50 MHz

    signal sync     : std_logic_vector(1 downto 0);
    signal stable   : std_logic;
    signal stable_d : std_logic;
    signal count    : integer range 0 to STABLE_CYCLES - 1;
begin

    process (clk, rst)
    begin
        if rst = '1' then
            sync     <= "11";
            stable   <= '1';
            stable_d <= '1';
            count    <= 0;
        elsif rising_edge(clk) then
            sync(0)  <= btn_n;
            sync(1)  <= sync(0);
            stable_d <= stable;

            if sync(1) = stable then
                count <= 0;
            elsif count = STABLE_CYCLES - 1 then
                stable <= sync(1);
                count  <= 0;
            else
                count <= count + 1;
            end if;
        end if;
    end process;

    -- Pulso de 1 ciclo na borda de descida do botao (pressionado)
    pulse <= stable_d and (not stable);

end rtl;
