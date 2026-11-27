# Explicação Linha a Linha — CPU Multiciclo de 16 bits em VHDL-93

Guia de estudo para a apresentação oral do projeto, cobrindo todos os **7 arquivos sintetizáveis (`rtl/`)** e os **3 testbenches (`sim/`)**.

---

## Sumário

1. [rtl/alu.vhd](#1-rtlaluvhd)
2. [rtl/register_file.vhd](#2-rtlregister_filevhd)
3. [rtl/control_unit.vhd](#3-rtlcontrol_unitvhd)
4. [rtl/datapath.vhd](#4-rtldatapathvhd)
5. [rtl/debouncer.vhd](#5-rtldebouncervhd)
6. [rtl/hex_display.vhd](#6-rtlhex_displayvhd)
7. [rtl/cpu_top.vhd](#7-rtlcpu_topvhd)
8. [sim/alu_tb.vhd](#8-simalu_tbvhd)
9. [sim/register_file_tb.vhd](#9-simregister_file_tbvhd)
10. [sim/cpu_tb.vhd](#10-simcpu_tbvhd)

---

## 1. `rtl/alu.vhd`

### Objetivo do Módulo
Executa as operações lógicas e aritméticas de 16 bits da CPU (`ADD`, `SUB`, `AND`, `OR` e `SLT` com sinal) sobre os operandos `a` e `b`, selecionadas pelo código `op` de 3 bits, e gera a flag combinacional `zero` utilizada nos desvios condicionais (`BEQ` e `BNE`).

### Explicação Detalhada Linha a Linha / Bloco a Bloco

```vhdl
library ieee;
use ieee.std_logic_1164.all; -- Tipos std_logic e std_logic_vector
use ieee.numeric_std.all;    -- Tipos signed/unsigned e operadores aritmeticos

entity alu is
    port (
        a      : in  std_logic_vector(15 downto 0); -- Operando A (vem de RegA)
        b      : in  std_logic_vector(15 downto 0); -- Operando B (vem de RegB ou Imediato)
        op     : in  std_logic_vector(2 downto 0);  -- Codigo da operacao (definido pela FSM)
        result : out std_logic_vector(15 downto 0); -- Resultado de 16 bits
        zero   : out std_logic                      -- '1' quando result = 0x0000
    );
end alu;

architecture rtl of alu is
    -- Sinal interno usado porque em VHDL nao podemos ler uma porta 'out' (result)
    -- diretamente em expressoes dentro da mesma architecture.
    signal r : std_logic_vector(15 downto 0);
begin

    -- Processo combinacional: reavalia sempre que a, b ou op mudam
    process (a, b, op)
    begin
        case op is
            when "000" => -- ADD: soma os vetores convertidos para unsigned e volta para std_logic_vector
                r <= std_logic_vector(unsigned(a) + unsigned(b));
            when "001" => -- SUB: subtracao sem sinal (em complemento de 2 o resultado em bits eh identico)
                r <= std_logic_vector(unsigned(a) - unsigned(b));
            when "010" => -- AND bit a bit
                r <= a and b;
            when "011" => -- OR bit a bit
                r <= a or b;
            when "100" => -- SLT (Set on Less Than): comparacao COM SINAL usando signed()
                if signed(a) < signed(b) then
                    r <= x"0001";
                else
                    r <= x"0000";
                end if;
            when others => -- Caso seguro para evitar latches em valores nao usados ("101".."111")
                r <= (others => '0');
        end case;
    end process;

    -- Atribuicoes concorrentes de saida
    result <= r;
    zero   <= '1' when r = x"0000" else '0';

end rtl;
```

* **Bibliotecas e conversões:** Em VHDL-93 padrão, `std_logic_vector` não possui operadores `+`, `-` ou `<` aritmético. Por isso convertemos `a` e `b` com `unsigned(...)` na soma/subtração e com `signed(...)` no `SLT`, convertendo o resultado de volta com `std_logic_vector(...)`.
* **Sinal intermediário `r`:** Em VHDL-93 não é permitido ler uma porta `out` (`result`) no lado direito de uma expressão (`zero <= '1' when result = ...`). O sinal interno `r` resolve isso de forma limpa.

### Pontos-Chave para a Apresentação
1. **Por que usar `signed(a) < signed(b)` no `SLT` e `unsigned` no `ADD`/`SUB`?**
   * No `SLT`, números negativos (bit 15 igual a `1`, como `0xFFFF` = `-1`) devem ser menores que positivos (`0x0001` = `+1`), exigindo interpretação em complemento de 2 (`signed`). Na soma e subtração em complemento de 2, a operação bit a bit é idêntica para `signed` e `unsigned`.
2. **A ULA possui clock? Como funciona a flag `zero`?**
   * Não. A ULA é puramente combinacional. A flag `zero` vale `'1'` sempre que `r = x"0000"`, sendo usada imediatamente pela `control_unit` nos estados `S_EXEC_BEQ` (`pc_write <= zero`) e `S_EXEC_BNE` (`pc_write <= not zero`).

---

## 2. `rtl/register_file.vhd`

### Objetivo do Módulo
Implementa o banco de 8 registradores de 16 bits (`R0` a `R7`), com duas portas de leitura assíncrona (`read_data1`, `read_data2`) e uma porta de escrita síncrona (`write_data` controlada por `reg_write`). Garante que `R0` seja sempre zero.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

```vhdl
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity register_file is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        reg_write  : in  std_logic;                     -- Habilita escrita na borda de subida
        read_reg1  : in  std_logic_vector(2 downto 0);  -- Endereco da porta de leitura 1 (Rj)
        read_reg2  : in  std_logic_vector(2 downto 0);  -- Endereco da porta de leitura 2 (Rk ou Ri)
        write_reg  : in  std_logic_vector(2 downto 0);  -- Endereco de escrita (Ri)
        write_data : in  std_logic_vector(15 downto 0); -- Dado a ser gravado
        read_data1 : out std_logic_vector(15 downto 0); -- Saida da leitura 1
        read_data2 : out std_logic_vector(15 downto 0)  -- Saida da leitura 2
    );
end register_file;

architecture rtl of register_file is
    -- Matriz de 8 posicoes de 16 bits
    type reg_array_t is array (0 to 7) of std_logic_vector(15 downto 0);
    signal regs : reg_array_t := (others => (others => '0'));
begin

    -- Processo sequencial: reset assincrono e escrita sincrona na borda de subida
    process (clk, rst)
    begin
        if rst = '1' then
            regs <= (others => (others => '0'));
        elsif rising_edge(clk) then
            -- Protecao de R0: so grava se reg_write = '1' e endereco /= "000"
            if reg_write = '1' and write_reg /= "000" then
                regs(to_integer(unsigned(write_reg))) <= write_data;
            end if;
        end if;
    end process;

    -- Leituras assincronas (combinacionais): R0 sempre retorna zero
    read_data1 <= (others => '0') when read_reg1 = "000" else regs(to_integer(unsigned(read_reg1)));
    read_data2 <= (others => '0') when read_reg2 = "000" else regs(to_integer(unsigned(read_reg2)));

end rtl;
```

* **Indexação do array:** `to_integer(unsigned(write_reg))` converte o vetor de 3 bits (`"000"` a `"111"`) em um inteiro de `0` a `7` para indexar `regs`.
* **Dupla proteção em `R0`:** Além de bloquear a escrita quando `write_reg = "000"`, as leituras retornam explicitamente `(others => '0')` quando `read_reg1 = "000"` ou `read_reg2 = "000"`.

### Pontos-Chave para a Apresentação
1. **Por que a leitura é assíncrona e a escrita é síncrona?**
   * No estado `S_DECODE`, `ir` já contém a instrução; com leitura assíncrona, `read_data1` e `read_data2` ficam disponíveis imediatamente antes da borda de subida que os grava em `RegA` e `RegB`. Já a escrita síncrona garante que o valor só seja alterado no instante exato da borda de subida quando `reg_write = '1'` e `en = '1'`.
2. **O que acontece se uma instrução tentar escrever em `R0` (ex.: `ADDI R0, R0, 5`)?**
   * A condição `write_reg /= "000"` impede a gravação em `regs(0)`, mantendo `R0` sempre igual a `0x0000`.

---

## 3. `rtl/control_unit.vhd`

### Objetivo do Módulo
Implementa a Máquina de Estados Finitos (FSM) multiciclo de 14 estados que coordena a execução de todas as instruções, gerando os sinais de controle do `datapath` e os sinais `ledg` (binário) e `ledr` (one-hot) para depuração na placa DE2-115.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

```vhdl
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity control_unit is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        en            : in  std_logic;                     -- Pulso do debouncer (ou '1' no testbench)
        opcode        : in  std_logic_vector(3 downto 0);  -- Bits 15..12 do IR
        zero          : in  std_logic;                     -- Flag zero da ULA
        pc_write      : out std_logic;                     -- Habilita escrita no PC
        pc_src        : out std_logic_vector(1 downto 0);  -- 00: PC+1 | 01: PC+imm | 10: JMP
        end_src       : out std_logic;                     -- 0: PC | 1: RegULA (endereco da RAM)
        rdm_src       : out std_logic;                     -- 0: ram_q | 1: RegB
        rdm_write     : out std_logic;                     -- Habilita captura no RDM
        ir_write      : out std_logic;                     -- Habilita captura da instrucao no IR
        rega_write    : out std_logic;                     -- Habilita captura em RegA
        regb_write    : out std_logic;                     -- Habilita captura em RegB
        reg_src2      : out std_logic;                     -- 0: Rk | 1: Ri (para ST, BEQ, BNE)
        alu_src_b     : out std_logic;                     -- 0: RegB | 1: Imediato estendido
        alu_op        : out std_logic_vector(2 downto 0);  -- Operacao da ULA
        alu_out_write : out std_logic;                     -- Habilita captura em RegULA
        reg_write     : out std_logic;                     -- Habilita escrita no banco de registradores
        mem_to_reg    : out std_logic;                     -- 0: RegULA | 1: ram_q (dado lido da RAM)
        mem_write     : out std_logic;                     -- Habilita escrita na RAM
        ledg          : out std_logic_vector(3 downto 0);  -- Codigo binario do estado
        ledr          : out std_logic_vector(13 downto 0)  -- Estado em one-hot
    );
end control_unit;
```

Na `architecture rtl`:
1. **Declaração dos estados:** `type estado_t is (S_FETCH, S_WAIT_MEM, S_DECODE, S_EXEC_R, S_WRITE_R, S_EXEC_ADDI, S_EXEC_LD_ADDR, S_EXEC_LD_MEM, S_EXEC_LD_WB, S_EXEC_ST_ADDR, S_EXEC_ST_MEM, S_EXEC_BEQ, S_EXEC_BNE, S_EXEC_JMP);` e `signal estado, prox_estado : estado_t;`.
2. **Processo síncrono (registrador de estado):**
   ```vhdl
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
   ```
   A FSM só muda de estado quando `en = '1'` na borda de subida do clock `CLOCK_50`.
3. **Processo combinacional (`process (estado, opcode, zero)`):**
   * Inicia atribuindo valor padrão `'0'` (ou `"00"`/`"000"`) a todas as saídas para **evitar inferência de latches**.
   * No `case estado is`, cada estado ativa exatamente os sinais necessários daquele ciclo (`S_WAIT_MEM` ativa `ir_write`, `rdm_src='0'`, `rdm_write='1'`; `S_EXEC_LD_WB` ativa `mem_to_reg='1'`, `reg_write='1'`, `rdm_src='0'`, `rdm_write='1'`; `S_EXEC_ST_ADDR` ativa `rdm_src='1'`, `rdm_write='1'` junto ao cálculo do endereço), define `ledg` (de `"0000"` a `"1101"`) e `ledr` (bit correspondente em `'1'`) explicitamente, e escolhe `prox_estado`.
   * Em `S_DECODE`, um `case opcode is` desvia para o fluxo da instrução (`S_EXEC_R`, `S_EXEC_ADDI`, `S_EXEC_LD_ADDR`, `S_EXEC_ST_ADDR`, `S_EXEC_BEQ`, `S_EXEC_BNE`, `S_EXEC_JMP`) ou retorna a `S_FETCH` para opcodes inválidos (`1011`–`1111`).
4. **Atribuição concorrente de `reg_src2`:**
   ```vhdl
   reg_src2 <= '1' when (opcode = "0111" or opcode = "1000" or opcode = "1001") else '0';
   ```
   Seleciona `Ri` como segundo operando de leitura nas instruções `ST` (`0111`), `BEQ` (`1000`) e `BNE` (`1001`), e `Rk` nas instruções Tipo R.

### Pontos-Chave para a Apresentação
1. **Por que todas as saídas recebem valores padrão no início do processo combinacional?**
   * Para garantir que nenhuma saída fique sem atribuição em algum ramo do `case`, o que faria o Quartus inferir *latches* indesejados.
2. **Por que a FSM usa `en = '1'` em vez de usar o botão `KEY0` diretamente como clock?**
   * Usar lógica combinacional/botão como clock tira o sinal da rede global de clock da FPGA (*clock tree*), causando *skew* e *glitches*. Com `CLOCK_50` único e `en`, todo o circuito permanece síncrono.

---

## 4. `rtl/datapath.vhd`

### Objetivo do Módulo
Contém a memória RAM unificada (`256 x 16` bits), os registradores internos (`pc`, `ir`, `rdm`, `reg_a`, `reg_b`, `reg_ula`), os multiplexadores de controle de fluxo, o extensor de sinal (`6 -> 16` bits), os somadores de `PC+1` e `PC+imm`, e instancia `register_file` e `alu` via declarações `component`.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

1. **Declaração da RAM unificada e `RDM`:**
   ```vhdl
   type ram_type is array (0 to 255) of std_logic_vector(15 downto 0);
   signal ram   : ram_type;
   signal ram_q : std_logic_vector(15 downto 0) := (others => '0');
   signal rdm   : std_logic_vector(15 downto 0) := (others => '0');

   attribute ram_init_file : string;
   attribute ram_init_file of ram : signal is "programa_teste.mif";
   ```
   * O atributo `ram_init_file` instrui o Quartus a inicializar os blocos de memória M9K com o arquivo `programa_teste.mif`.
   * `ram_q` é a saída registrada da RAM e `rdm` é o Registrador de Dados da Memória, que recebe `ram_q` (`rdm_src = '0'`) ou `reg_b` (`rdm_src = '1'`).
   * Na simulação no ModelSim, o script `sim/cpu_tb.do` carrega `../mif/programa_teste.mif` diretamente em `/cpu_tb/u_datapath/ram` usando `mem load`.

2. **Registradores internos (borda de subida com `rst` e `en`):**
   * `pc`, `ir`, `rdm`, `reg_a`, `reg_b` e `reg_ula` são atualizados em `rising_edge(clk)` quando `en = '1'` e seus respectivos sinais `*_write` estão em `'1'`.
   * Quando `rdm_write = '1'`, `rdm` captura `reg_b` se `rdm_src = '1'` (estado `S_EXEC_ST_ADDR`), ou `ram_q` se `rdm_src = '0'` (`S_WAIT_MEM` e `S_EXEC_LD_WB`).

3. **Processo exclusivo da RAM (sem `rst`):**
   ```vhdl
   -- O bloco sincrono da RAM ja registra o endereco na entrada,
   -- fazendo o papel do REM sem adicionar 1 ciclo extra de latencia.
   mem_addr <= reg_ula(7 downto 0) when end_src = '1' else pc(7 downto 0);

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
   ```
   * Não há `rst` na RAM para que o Quartus consiga inferir memória em bloco (M9K).
   * Como `mem_addr` vem direto do MUX (`pc` ou `reg_ula`), sem registrador `REM`, a leitura atualiza `ram_q` em uma única borda de subida.

4. **Extensão de sinal, somadores e MUXes:**
   * `imm_ext <= (15 downto 6 => ir(5)) & ir(5 downto 0);` replica o bit de sinal `ir(5)` para os bits `15..6`.
   * `pc_inc <= std_logic_vector(unsigned(pc) + 1);`
   * `pc_br  <= std_logic_vector(unsigned(pc) + unsigned(imm_ext));`
   * `pc_jmp <= "0000" & ir(11 downto 0);` (zero-extension de 12 para 16 bits).
   * `with pc_src select pc_next <= ...` seleciona o próximo valor de `PC`.
   * `rs2_addr` escolhe `ir(11 downto 9)` (`Ri`) ou `ir(5 downto 3)` (`Rk`).
   * `wb_data <= ram_q when mem_to_reg = '1' else reg_ula;` escolhe `ram_q` (`LD`) ou `reg_ula` (Tipo R / `ADDI`), garantindo que o banco grave o dado já estável na saída da RAM em `S_EXEC_LD_WB` enquanto `rdm` captura `ram_q` na mesma borda para exibição em `HEX7–4`.
   * `rf_we <= en and reg_write;` garante que o banco só grave quando `en = '1'`.
   * `alu_b` escolhe `imm_ext` ou `reg_b`.
   * `register_file` e `alu` são declarados via `component` na `architecture` e instanciados por nome.

### Pontos-Chave para a Apresentação
1. **Como funciona a leitura da memória em apenas 1 ciclo de espera (`S_WAIT_MEM`) usando apenas `rising_edge(clk)`?**
   * No estado `S_FETCH`, `end_src = '0'` coloca `PC` diretamente em `mem_addr`. Na borda de subida ao final de `S_FETCH`, a RAM registra `ram(PC)` em `ram_q` (e `PC` incrementa para `PC + 1`). Assim, durante todo o estado `S_WAIT_MEM`, `ram_q` já contém a instrução válida, que é capturada por `IR` e `RDM` na borda seguinte.
2. **Por que o processo da RAM não possui sinal de `rst`?**
   * Memórias dedicadas (M9K) da FPGA Cyclone IV não possuem *reset* síncrono/assíncrono para todas as células de memória. Se houvesse `if rst = '1' then ram <= ...`, o Quartus sintetizaria a RAM usando milhares de registradores lógicos (FFs) em vez de blocos M9K.

---

## 5. `rtl/debouncer.vhd`

### Objetivo do Módulo
Filtra o ruído mecânico (*bounce*) do botão `KEY[0]` da placa DE2-115 e gera um pulso limpo (`pulse`) com duração exata de **1 ciclo de clock** (20 ns em 50 MHz) a cada pressionamento do botão.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

```vhdl
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debouncer is
    port (
        clk   : in  std_logic;
        rst   : in  std_logic;
        btn_n : in  std_logic; -- Botao ativo baixo (solto = '1', pressionado = '0')
        pulse : out std_logic  -- Pulso de 1 ciclo de clock ao pressionar
    );
end debouncer;

architecture rtl of debouncer is
    constant STABLE_CYCLES : integer := 500000; -- 10 ms em 50 MHz (500.000 * 20 ns)

    signal sync     : std_logic_vector(1 downto 0); -- Sincronizador de 2 FFs
    signal stable   : std_logic;                    -- Estado filtrado do botao
    signal stable_d : std_logic;                    -- Estado anterior de 'stable' (atraso de 1 ciclo)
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
            -- 1. Sincroniza entrada assincrona para evitar metaestabilidade
            sync(0)  <= btn_n;
            sync(1)  <= sync(0);
            -- 2. Guarda valor anterior para detectar borda de descida
            stable_d <= stable;

            -- 3. Filtro por contador: exige 10 ms estaveis antes de aceitar mudanca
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

    -- Detector de borda de descida: '1' apenas no ciclo em que stable vai de '1' para '0'
    pulse <= stable_d and (not stable);

end rtl;
```

### Pontos-Chave para a Apresentação
1. **Por que existem dois flip-flops (`sync(0)` e `sync(1)`) na entrada `btn_n`?**
   * Para evitar metaestabilidade, já que o pressionamento do botão pelo usuário é assíncrono em relação ao clock de 50 MHz.
2. **O que garante que a CPU avance apenas 1 estado mesmo se o usuário segurar `KEY[0]` pressionado?**
   * A expressão `pulse <= stable_d and (not stable)` só vale `'1'` durante exatamente 1 ciclo de clock (quando `stable` passa de `'1'` para `'0'`). Enquanto o botão continuar pressionado, `stable_d` também passa a `'0'` e `pulse` volta imediatamente a `'0'`.

---

## 6. `rtl/hex_display.vhd`

### Objetivo do Módulo
Converte um valor binário de 4 bits (`nibble`, de `0x0` a `0xF`) nos 7 sinais de segmento (`g f e d c b a`) em lógica **ativo baixo** (ânodo comum) para os displays de 7 segmentos da DE2-115.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

```vhdl
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity hex_display is
    port (
        nibble : in  std_logic_vector(3 downto 0);
        seg    : out std_logic_vector(6 downto 0)
    );
end hex_display;

architecture rtl of hex_display is
begin

    -- Mapeamento combinacional direto com "with ... select"
    -- Bit 6 = g, Bit 0 = a. '0' acende o segmento, '1' apaga.
    with nibble select seg <=
        "1000000" when x"0", -- Acende a,b,c,d,e,f (g apagado)
        "1111001" when x"1",
        ...
        "0001110" when x"F",
        "1111111" when others;

end rtl;
```

### Pontos-Chave para a Apresentação
1. **Por que o dígito `0` é `"1000000"` e não `"0111111"`?**
   * Porque os displays da placa DE2-115 são do tipo **ânodo comum** (ativo baixo): o segmento acende com nível lógico `'0'` e apaga com `'1'`. Como `seg(6)` é o segmento central `g`, para formar o `0` apenas `g` fica apagado (`'1'`).

---

## 7. `rtl/cpu_top.vhd`

### Objetivo do Módulo
É a entidade *top-level* sintetizada no Quartus. Conecta os pinos físicos da placa DE2-115 (`CLOCK_50`, `KEY`, `SW`, `HEX0..HEX7`, `LEDG`, `LEDR`) aos módulos `debouncer`, `control_unit`, `datapath` e às 8 instâncias de `hex_display`.

### Explicação Detalhada Linha a Linha / Bloco a Bloco

* **Reset sincronizado:** Um processo em `rising_edge(CLOCK_50)` passa `not KEY(1)` por dois flip-flops (`rst_meta` e `rst`), transformando o botão ativo baixo `KEY(1)` em um sinal de reset ativo alto síncrono com o clock.
* **Controle de passo:** `u_debouncer` recebe `KEY(0)` e gera `step_en`, ligado à entrada `en` de `u_control` e `u_datapath`.
* **Interconexão Controle ↔ Datapath:** Todos os sinais de controle (`pc_write`, `pc_src`, `end_src`, `rdm_src`, `rdm_write`, `ir_write`, `rega_write`, `regb_write`, `reg_src2`, `alu_src_b`, `alu_op`, `alu_out_write`, `reg_write`, `mem_to_reg`, `mem_write`) e retorno (`opcode`, `zero`) são ligados diretamente por sinais internos, com os submódulos declarados via `component`.
* **Displays e LEDs:**
  * `HEX3..HEX0` recebem os 4 *nibbles* de `pc`.
  * `hex_hi <= reg_ula when SW(17) = '1' else rdm;` seleciona entre `RegULA` e `mem_data_out` para exibição em `HEX7..HEX4`.
  * `LEDG <= "00000" & ledg_state;` (4 bits inferiores) e `LEDR <= "0000" & ledr_state;` (14 bits inferiores).

### Pontos-Chave para a Apresentação
1. **Como o usuário na bancada sabe em qual estado a CPU está e qual instrução/dado está sendo manipulado?**
   * `LEDG[3:0]` mostra o número do estado em binário (`0` a `13`), `LEDR[13:0]` acende um LED por estado em *one-hot*, `HEX3–0` exibem o `PC` e `HEX7–4` exibem `mem_data_out` (`SW17=0`) ou `RegULA` (`SW17=1`).

---

## 8. `sim/alu_tb.vhd`

### Objetivo do Módulo
Testbench unitário em VHDL-93 para validar todas as operações da ULA (`ADD`, `SUB`, `AND`, `OR`, `SLT`) e a flag `zero`.

### Explicação Detalhada Bloco a Bloco
* Declara o componente `alu` e sinais locais inicializados em zero (`a`, `b`, `op`) e saídas (`result`, `zero`), instanciando `dut : alu`.
* No processo de estímulo sequencial, aplica 8 casos de teste com `wait for 20 ns;` e verifica cada resultado com `assert ... report ... severity error;`, incluindo soma com *overflow* (`0xFFFF + 0x0001 = 0x0000` com `zero = '1'`) e comparação com sinal (`0xFFFF < 0x0001`).

### Pontos-Chave para a Apresentação
1. **Por que há `wait for 20 ns;` após atribuir `op`, `a` e `b` antes do `assert`?**
   * Em VHDL, atribuições de sinais só são efetivadas após o próximo ciclo delta / avanço de tempo da simulação. O `wait` permite que a lógica combinacional da ULA propague o resultado antes da verificação.

---

## 9. `sim/register_file_tb.vhd`

### Objetivo do Módulo
Testbench unitário em VHDL-93 para validar escrita/leitura em `R1` e `R2`, bloqueio de escrita em `R0` e respeito ao sinal `reg_write = '0'`.

### Explicação Detalhada Bloco a Bloco
* Gera clock de 50 MHz contínuo com `clk <= not clk after 10 ns;`.
* Aplica `rst <= '1'` por `30 ns`, libera o reset e, sincronizado com `wait until rising_edge(clk);`, escreve `0x000A` em `R1` e `0x0014` em `R2`.
* Tenta escrever `0xFFFF` em `R0` e verifica via `assert` que `R0` continua `0x0000`.
* Desabilita `reg_write <= '0'`, tenta sobrescrever `R1` com `0xDEAD` e confirma que `R1` permanece `0x000A`.

### Pontos-Chave para a Apresentação
1. **Como o testbench garante que a escrita em `R0` realmente foi bloqueada pelo hardware?**
   * Ele habilita `reg_write <= '1'`, coloca `write_reg <= "000"` e `write_data <= x"FFFF"`, aguarda uma borda de subida do clock e, em seguida, lê `read_reg1 <= "000"` verificando `assert read_data1 = x"0000"`.

---

## 10. `sim/cpu_tb.vhd`

### Objetivo do Módulo
Testbench de integração em VHDL-93 que conecta `control_unit` e `datapath`, gera clock de 50 MHz, aplica reset, mantém `en <= '1'` e executa o programa inicializado na RAM (`programa_teste`) para inspeção das formas de onda no ModelSim.

### Explicação Detalhada Bloco a Bloco
* Instancia `u_control` (`control_unit`) e `u_datapath` (`datapath`) declarados via `component`, interligando todos os sinais de controle e observação (`dbg_pc`, `dbg_rdm`, `dbg_ula`, `ledg`, `ledr`).
* A memória RAM (`u_datapath/ram`) é carregada no ModelSim pelo script `sim/cpu_tb.do` via `mem load -i ../mif/programa_teste.mif -format mti /cpu_tb/u_datapath/ram`.
* Gera clock com `clk <= not clk after 10 ns;`.
* No processo de estímulo: aplica `rst <= '1'` e `en <= '1'` por `40 ns` (2 ciclos de clock), depois `rst <= '0'` e `wait for 1000 ns;` (50 ciclos, suficiente para os 36 ciclos do `programa_teste` até o laço final `JMP 6`), encerrando com `wait;`.

### Pontos-Chave para a Apresentação
1. **Por que `en` é mantido em `'1'` no `cpu_tb.vhd` se na placa ele vem do `debouncer`?**
   * Na placa física, `en` pulsa uma vez por aperto do botão `KEY[0]` para permitir avanço passo a passo humano. Na simulação, manter `en <= '1'` faz a CPU executar um estado por ciclo de clock (20 ns), permitindo simular um programa completo em menos de 1 µs.
2. **Como observar na forma de onda do ModelSim se o `programa_teste` executou corretamente?**
   * Observando `dbg_pc` avançar de `0000` até `0006` e permanecer em loop (`0006` -> `0007` -> `0006`), `dbg_ula` calcular `0005`, `0003`, `0008` (`ADD`), `0005` (`SUB`), `0014` (`20`, endereço de `ST`/`LD`), e `dbg_rdm` retornar `0008` no `LD R5, R0, 20`.
