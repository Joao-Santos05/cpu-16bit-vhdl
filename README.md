# Processador de 16-bits em VHDL

CPU multiciclo de 16 bits em **VHDL-93** padrão para a placa **Terasic DE2-115** (Cyclone IV E `EP4CE115F29C7`), desenvolvida para a disciplina de Arquitetura de Sistemas Computacionais (PUC-Campinas).

## Características Principais

* **VHDL-93 puro:** Utiliza apenas `ieee.std_logic_1164` e `ieee.numeric_std`, sem pacotes proprietários (`altera_mf`), `generics` de largura ou recursos do VHDL-2008.
* **Memória Unificada (256 × 16 bits):** Inferida diretamente em `rtl/datapath.vhd` com borda de subida única (`rising_edge(clk)`) e atributo `ram_init_file` para inicialização via `.mif` no Quartus.
* **Clock único (`CLOCK_50`) com `enable`:** O botão `KEY0` passa pelo `debouncer` e gera um pulso de 1 ciclo de clock (`en`) que avança a FSM e habilita os registradores.
* **11 Instruções (ISA de 16 bits):** `ADD`, `SUB`, `AND`, `OR`, `SLT`, `ADDI`, `LD`, `ST`, `BEQ`, `BNE` e `JMP`.

## Estrutura do Repositório

```
rtl/
  alu.vhd            ULA de 16 bits (ADD, SUB, AND, OR, SLT) + flag zero
  register_file.vhd  Banco de 8 registradores de 16 bits (R0 fixo em zero)
  control_unit.vhd   FSM multiciclo de 14 estados + saídas de LEDs
  datapath.vhd       Caminho de dados, RAM 256x16, registradores e multiplexadores
  debouncer.vhd      Filtro de bounce do botão KEY0 (pulso de 1 ciclo)
  hex_display.vhd    Conversor hexadecimal para display de 7 segmentos (ativo baixo)
  cpu_top.vhd        Top-level conectado aos pinos da DE2-115

sim/
  alu_tb.vhd            Testbench da ULA
  register_file_tb.vhd  Testbench do banco de registradores
  cpu_tb.vhd            Testbench da CPU executando o programa padrão
  cpu_tb.do             Script simples para compilação e simulação no ModelSim

mif/                    Programas de teste (.mif)
quartus/                Projeto Quartus (cpu_top.qpf, cpu_top.qsf e programa_teste.mif)
```

## Convenções da ISA

| Tipo | Formato | Instruções |
|---|---|---|
| R | `op[15:12] Ri[11:9] Rj[8:6] Rk[5:3] 000` | `ADD`, `SUB`, `AND`, `OR`, `SLT`: `Ri ← Rj op Rk` |
| I | `op[15:12] Ri[11:9] Rj[8:6] imm[5:0]` | `ADDI` (`Ri ← Rj + imm`), `LD` (`Ri ← M[Rj + imm]`), `ST` (`M[Rj + imm] ← Ri`), `BEQ`/`BNE` (`Ri, Rj`) |
| J | `op[15:12] addr[11:0]` | `JMP` (`PC ← 0000 & addr`) |

* `R0` sempre retorna `0` e ignora escritas.
* `PC` é incrementado em `S_FETCH` (`PC ← PC + 1`); desvios usam `PC + SExt(imm)`.

## Simulação no ModelSim

Dentro da pasta `sim/`, execute:

```tcl
do cpu_tb.do
```

O script compila os arquivos com `vcom -93` e abre as formas de onda do `cpu_tb` (que executa o `programa_teste` já inicializado na RAM para simulação comportamental). Para simular os módulos isolados, execute `vsim work.alu_tb` ou `vsim work.register_file_tb`.

## Síntese no Quartus e Uso na DE2-115

1. Abra `quartus/cpu_top.qpf` no Quartus Prime.
2. Compile o projeto (o arquivo `quartus/programa_teste.mif` já é referenciado pelo atributo `ram_init_file` em `rtl/datapath.vhd`).
3. Grave o `.sof` na placa DE2-115.

| Pino / Periférico | Função |
|---|---|
| `KEY1` | Reset (ativo baixo) |
| `KEY0` | Avança 1 estado da FSM |
| `SW17` | `HEX7–4`: `0` = dado da memória (`RDM`), `1` = saída registrada da ULA (`RegULA`) |
| `HEX3–0` | Valor atual do `PC` em hexadecimal |
| `LEDG[3:0]` | Código binário do estado atual da FSM (`0000` a `1101`) |
| `LEDR[13:0]` | Estado atual da FSM em *one-hot* |

Para testar outro programa `.mif` da pasta `mif/`, copie-o para `quartus/programa_teste.mif` (ou atualize o nome em `ram_init_file` no `rtl/datapath.vhd` e no `quartus/cpu_top.qsf`) e recompile.
