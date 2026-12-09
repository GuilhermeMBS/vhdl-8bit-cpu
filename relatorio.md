# Projeto e Implementação de um Processador (CPU) de 8 Bits em FPGA

**Disciplina:** Computação Digital   
**Professor:** Felipe Calliari (`calliari@puc-rio.br`)   
**Plataforma Alvo:** FPGA Xilinx Spartan-3E (`xc3s500e-4fg320`) — Xilinx ISE   
**Autores:** João Pedro Capechi Telhado (2410535) e Guilherme Machado de Bragança Soares (2410804)   
**Data:** 07/12/2026

---

## Sumário

1. [Introdução e Objetivos](#1-introdução-e-objetivos)
2. [Arquitetura do Conjunto de Instruções (ISA)](#2-arquitetura-do-conjunto-de-instruções-isa)
   * 2.1 [Organização de Registradores e Memória](#21-organização-de-registradores-e-memória)
   * 2.2 [Formato e Codificação das Instruções](#22-formato-e-codificação-das-instruções)
   * 2.3 [Tabela Completa de Instruções](#23-tabela-completa-de-instruções)
   * 2.4 [Instruções de 2 Bytes, Saltos Condicionais e Opcodes Não Usados](#24-instruções-de-2-bytes-saltos-condicionais-e-opcodes-não-usados)
3. [Diagrama de Blocos e Caminho de Dados (Datapath)](#3-diagrama-de-blocos-e-caminho-de-dados-datapath)
   * 3.1 [Hierarquia de Módulos do Projeto](#31-hierarquia-de-módulos-do-projeto)
   * 3.2 [Diagrama Completo do Caminho de Dados](#32-diagrama-completo-do-caminho-de-dados)
   * 3.3 [Sincronismo de Meio Ciclo entre CPU e Memória RAM](#33-sincronismo-de-meio-ciclo-entre-cpu-e-memória-ram)
4. [Descrição Detalhada das Unidades em VHDL](#4-descrição-detalhada-das-unidades-em-vhdl)
   * 4.1 [Unidade Lógica e Aritmética (`ALU.vhd`)](#41-unidade-lógica-e-aritmética-aluvhd)
   * 4.2 [Memória RAM Estática (`RAM.vhd`)](#42-memória-ram-estática-ramvhd)
   * 4.3 [Unidade Central de Processamento (`CPU.vhd`)](#43-unidade-central-de-processamento-cpuvhd)
   * 4.4 [Divisor de Clock (`clk_div.vhd`)](#44-divisor-de-clock-clk_divvhd)
   * 4.5 [Controlador do Display LCD (`lcd_ctrl.vhd`)](#45-controlador-do-display-lcd-lcd_ctrlvhd)
   * 4.6 [Módulo Principal (`main.vhd`) e Pinagem (`main.ucf`)](#46-módulo-principal-mainvhd-e-pinagem-mainucf)
5. [Máquina de Estados da Unidade de Controle (UC)](#5-máquina-de-estados-da-unidade-de-controle-uc)
   * 5.1 [Diagrama de Transição de Estados](#51-diagrama-de-transição-de-estados)
   * 5.2 [Micro-operações por Estado e Grupo de Instruções](#52-micro-operações-por-estado-e-grupo-de-instruções)
   * 5.3 [Rastreamento Ciclo a Ciclo de Instruções Representativas](#53-rastreamento-ciclo-a-ciclo-de-instruções-representativas)
6. [Interface com o Usuário (LEDs, Display LCD e Reset)](#6-interface-com-o-usuário-leds-display-lcd-e-reset)
   * 6.1 [Mapeamento dos LEDs de Clock e Flags](#61-mapeamento-dos-leds-de-clock-e-flags)
   * 6.2 [Exibição Dinâmica no Display LCD 16x2](#62-exibição-dinâmica-no-display-lcd-16x2)
   * 6.3 [Inicialização e Reset Síncrono por Chave Física](#63-inicialização-e-reset-síncrono-por-chave-física)
7. [Programas em Assembly e Análise de Execução](#7-programas-em-assembly-e-análise-de-execução)
   * 7.1 [Programa Demonstrativo: Sequência de Fibonacci (`fibonacci_ram`)](#71-programa-demonstrativo-sequência-de-fibonacci-fibonacci_ram)
   * 7.2 [Tabela Passo a Passo da Execução (Fibonacci)](#72-tabela-passo-a-passo-da-execução-fibonacci)
   * 7.3 [Programa de Cobertura da ISA (`isa_ram`)](#73-programa-de-cobertura-da-isa-isa_ram)
   * 7.4 [Programa Completo: Ordenação por Seleção e Contador de Carry (`final_ram`)](#74-programa-completo-ordenação-por-seleção-e-contador-de-carry-final_ram)
8. [Verificação, Simulação e Testes em Hardware](#8-verificação-simulação-e-testes-em-hardware)
   * 8.1 [Estratégia de Verificação Modular no ISim](#81-estratégia-de-verificação-modular-no-isim)
   * 8.2 [Detalhamento dos Testbenches](#82-detalhamento-dos-testbenches)
   * 8.3 [Testes na Placa Spartan-3E e Registro de Evidências](#83-testes-na-placa-spartan-3e-e-registro-de-evidências)
9. [Conclusão](#9-conclusão)

---

## 1. Introdução e Objetivos

Este relatório documenta o projeto arquitetural, a descrição em VHDL, a verificação funcional por simulação e a validação em hardware de um **processador (CPU) completo de 8 bits**, implementado em FPGA **Xilinx Spartan-3E (`xc3s500e-4fg320`)** por meio da suíte **Xilinx ISE**.

O projeto consolida os fundamentos de sistemas digitais desenvolvidos na disciplina de Computação Digital — lógica combinacional, circuitos sequenciais síncronos, máquinas de estados finitos (FSM), inferência de *Block RAM*, aritmética binária, cruzamento de domínios de clock (*clock domain crossing*) e controle de periféricos — em um sistema integrado capaz de executar programas arbitrários carregados diretamente na memória RAM.

Os requisitos funcionais e arquiteturais atendidos pela implementação são:

* **Palavra uniforme de 8 bits:** instruções, dados, endereços de memória e todos os registradores (inclusive `PC` e `SP`) possuem largura de 8 bits.
* **Arquitetura de registradores:** 4 registradores de propósito geral (`Ra`, `Rb`, `Rc`, `Rd`) e 5 registradores especiais (`IR`, `PC`, `SP`, `MAR`, `MBR`).
* **Memória RAM síncrona ($256 \times 8$ bits):** inicializada no próprio arquivo VHDL com o código de máquina do programa, mantendo a posição `0xFF` (`255`) reservada para interface com o display LCD e preservando a assinatura da entidade `RAM_8x256` para substituição imediata de programas.
* **ALU puramente assíncrona:** circuito combinacional sem entrada de clock, responsável por todas as operações aritméticas e lógicas (inclusive incremento e decremento), com cálculo das 6 flags (`ZERO`, `NEGATIVE`, `OVERFLOW`, `EQUAL`, `GREATER`, `SMALLER`).
* **Unidade de Controle (UC) por FSM:** implementação dos ciclos `FETCH`, `DECODE`, `EXECUTE` e `WRITE`, com armazenamento das flags em flip-flops internos apenas ao término de instruções válidas da ALU e inicialização obrigatória do ponteiro de pilha em `SP = 254` (`0xFE`).
* **Temporização configurável:** redução do clock da CPU para $2\text{ Hz}$ (totalizando $2,0\text{ s}$ por instrução completa para inspeção visual passo a passo), mantendo o controlador do LCD no clock nativo de $50\text{ MHz}$ e permitindo parametrização via `generic` para aceleração em testes extensos ou simulação.
* **Interface de saída completa:** espelhamento do clock da CPU e das 6 flags nos LEDs da placa, e exibição contínua no LCD 16x2 da instrução atual em Assembly (Linha 1) e do conteúdo decimal de `MEM[255]` (Linha 2).

---

## 2. Arquitetura do Conjunto de Instruções (ISA)

### 2.1 Organização de Registradores e Memória

Com barramento de endereços de 8 bits, o processador endereça $2^8 = 256$ posições de memória (`0x00` a `0xFF`), compartilhadas entre código de programa, variáveis globais, pilha e saída mapeada em memória (arquitetura de Von Neumann):

* **Banco de registradores de propósito geral (`regs(0 to 3)`):** quatro registradores de 8 bits endereçados por 2 bits — `Ra` (`00`), `Rb` (`01`), `Rc` (`10`) e `Rd` (`11`).
* **`PC` (*Program Counter*):** aponta para o endereço da instrução corrente na RAM; inicializado em `0x00` durante o reset.
* **`SP` (*Stack Pointer*):** aponta para a próxima posição livre da pilha. A pilha cresce no sentido decrescente de endereços (`push` grava em `MEM[SP]` e decrementa `SP`; `pop` lê `MEM[SP + 1]` e incrementa `SP`). Como o endereço `255` (`0xFF`) está reservado para escrita no display LCD, `SP` é inicializado obrigatoriamente em **`254` (`0xFE`)**.
* **`IR` (*Instruction Register*):** armazena o primeiro byte (opcode) da instrução em execução, permanecendo espelhado na Linha 1 do LCD.
* **`MAR` (*Memory Address Register*):** conectado diretamente à entrada `ADDR` da RAM, define o endereço alvo de cada operação de leitura ou escrita.
* **`MBR` (*Memory Buffer Register*):** retém o dado a ser gravado na RAM (`DIN`) ou o segundo byte lido da memória nas instruções de 2 bytes (`ldi` e `jmp`).
* **`operand_reg` (registrador auxiliar de exibição):** preserva o segundo byte de `ldi`, `st` e `jmp` para que o controlador do LCD apresente o imediato ou endereço hexadecimal junto à sigla da instrução.
* **Flip-flops de flags na UC:** seis registradores de 1 bit (`flag_zero_reg`, `flag_negative_reg`, `flag_overflow_reg`, `flag_equal_reg`, `flag_greater_reg`, `flag_smaller_reg`) que preservam o estado da última operação válida da ALU.

### 2.2 Formato e Codificação das Instruções

Toda instrução ocupa 1 byte base; as instruções `ldi`, `st` e `jmp` consomem um segundo byte contíguo localizado em `PC + 1` (denominado `ADDR` ou `IMM`). O byte base obedece à seguinte divisão de campos:

| Bits `[7:4]` | Bits `[3:2]` | Bits `[1:0]` |
| :---: | :---: | :---: |
| **Opcode** | **Rx** | **Ry** (2 operandos) ou **Função** (1 operando) |

| Registrador | Código Binário |
| :---: | :---: |
| `Ra` | `00` |
| `Rb` | `01` |
| `Rc` | `10` |
| `Rd` | `11` |

Como exemplo de codificação, `add Rc, Rb` corresponde a `0000 10 01` (`0x09`) e `dec Rd` corresponde a `0010 11 01` (`0x2D`).

### 2.3 Tabela Completa de Instruções

| Categoria | Assembly | Codificação (`[7:4] [3:2] [1:0]`) | Operação Semântica | Atualiza Flags |
| :--- | :--- | :---: | :--- | :---: |
| Aritmético | `add Rx, Ry` | `0000 Rx Ry` | $Rx \leftarrow Rx + Ry$; $PC \leftarrow PC + 1$ | Sim |
| Aritmético | `sub Rx, Ry` | `0001 Rx Ry` | $Rx \leftarrow Rx - Ry$; $PC \leftarrow PC + 1$ | Sim |
| Aritmético | `inc Rx` | `0010 Rx 00` | $Rx \leftarrow Rx + 1$; $PC \leftarrow PC + 1$ | Sim |
| Aritmético | `dec Rx` | `0010 Rx 01` | $Rx \leftarrow Rx - 1$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `and Rx, Ry` | `0011 Rx Ry` | $Rx \leftarrow Rx \mathbin{\&} Ry$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `or Rx, Ry` | `0100 Rx Ry` | $Rx \leftarrow Rx \mid Ry$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `not Rx` | `0101 Rx 00` | $Rx \leftarrow \sim Rx$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `xor Rx, Ry` | `0110 Rx Ry` | $Rx \leftarrow Rx \oplus Ry$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `rol Rx` | `0111 Rx 00` | $Rx \leftarrow Rx[6..0] \mathbin{\&} Rx[7]$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `ror Rx` | `0111 Rx 01` | $Rx \leftarrow Rx[0] \mathbin{\&} Rx[7..1]$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `lsl Rx` | `0111 Rx 10` | $Rx \leftarrow Rx[6..0] \mathbin{\&} 0$; $PC \leftarrow PC + 1$ | Sim |
| Lógico | `lsr Rx` | `0111 Rx 11` | $Rx \leftarrow 0 \mathbin{\&} Rx[7..1]$; $PC \leftarrow PC + 1$ | Sim |
| Memória | `push Rx` | `1000 Rx 00` | $MEM[SP] \leftarrow Rx$; $SP \leftarrow SP - 1$; $PC \leftarrow PC + 1$ | Não |
| Memória | `pop Rx` | `1000 Rx 01` | $Rx \leftarrow MEM[SP + 1]$; $SP \leftarrow SP + 1$; $PC \leftarrow PC + 1$ | Não |
| Memória | `st Rx, ADDR` | `1000 Rx 10` | $MEM[MEM[PC + 1]] \leftarrow Rx$; $PC \leftarrow PC + 2$ | Não |
| Memória | `ldi Rx, IMM` | `1000 Rx 11` | $Rx \leftarrow MEM[PC + 1]$; $PC \leftarrow PC + 2$ | Não |
| Memória | `ldr Rx, [Ry]` | `1001 Rx Ry` | $Rx \leftarrow MEM[Ry]$; $PC \leftarrow PC + 1$ | Não |
| Memória | `str Rx, [Ry]` | `1010 Rx Ry` | $MEM[Ry] \leftarrow Rx$; $PC \leftarrow PC + 1$ | Não |
| Memória | `mov Rx, Ry` | `1011 Rx Ry` | $Rx \leftarrow Ry$; $PC \leftarrow PC + 1$ | Não |
| Saltos | `jmp ADDR` | `1100 00 00` | $PC \leftarrow MEM[PC + 1]$ | Não |
| Saltos | `jmpr Rx` | `1100 Rx 01` | $PC \leftarrow Rx$ | Não |
| Saltos | `bz Rx` | `1100 Rx 10` | Se $Z = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bnz Rx` | `1100 Rx 11` | Se $Z = 0$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bcs Rx` | `1101 Rx 00` | Se $OVF = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bcc Rx` | `1101 Rx 01` | Se $OVF = 0$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `beq Rx` | `1101 Rx 10` | Se $EQ = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bneq Rx` | `1101 Rx 11` | Se $EQ = 0$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bgt Rx` | `1110 Rx 00` | Se $GT = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `blt Rx` | `1110 Rx 01` | Se $SM = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Saltos | `bneg Rx` | `1110 Rx 10` | Se $N = 1$: $PC \leftarrow Rx$; senão $PC \leftarrow PC + 1$ | Não |
| Controle | `nop` | `1111 00 00` | Nenhuma operação; $PC \leftarrow PC + 1$ | Não |
| Controle | `halt` | `1111 11 11` | Fim do programa; $PC \leftarrow PC$ | Não |

### 2.4 Instruções de 2 Bytes, Saltos Condicionais e Opcodes Não Usados

Três regras da ISA condicionam diretamente o projeto da Unidade de Controle:

1. **Instruções de 2 bytes (`ldi`, `st`, `jmp`):** o byte armazenado em `PC + 1` nunca deve ser interpretado como instrução. Em `ldi Rx, IMM` e `st Rx, ADDR`, o contador de programa avança de `PC` para `PC + 2`; em `jmp ADDR`, o registrador `PC` recebe diretamente o byte `ADDR`. Não há instrução de leitura direta por endereço fixo: para ler uma posição constante da RAM, utiliza-se a sequência `ldi Ry, ADDR` seguida de `ldr Rx, [Ry]`.
2. **Saltos condicionais (*branches*):** em todas as instruções condicionais (`bz` a `bneg`), `Rx` guarda exclusivamente o **endereço de destino** do desvio. A condição avaliada provém dos flip-flops de flags gravados pela última instrução da ALU, os quais permanecem intactos através de instruções intermediárias de `ldi`, `mov`, `push`, `pop`, `st`, `str` ou `ldr`.
3. **Opcodes não usados:** qualquer padrão binário ausente da tabela — especificamente `0010 Rx 10`, `0010 Rx 11`, `0101 Rx 01/10/11`, `1100 Rx 00` com $Rx \neq 00$, `1110 Rx 11` e `1111 xx xx` fora de `0xF0` e `0xFF` — é tratado como `nop`: nenhum registrador, flag ou posição de memória sofre alteração, e $PC \leftarrow PC + 1$.

---

## 3. Diagrama de Blocos e Caminho de Dados (Datapath)

### 3.1 Hierarquia de Módulos do Projeto

O sistema sintetizável é estruturado em seis arquivos VHDL e um arquivo de restrições físicas (`.ucf`), além de quatro *testbenches* dedicados à simulação comportamental:

```text
main (main.vhd) [Top-Level — 50 MHz | Constraints: main.ucf]
├── u_clk_div (clk_div.vhd)   --> Divisor de clock (50 MHz -> clk_cpu)
├── u_cpu     (CPU.vhd)       --> Registradores, flags e FSM da Unidade de Controle
│   └── u_alu (ALU.vhd)       --> ALU combinacional assíncrona (9 bits unsigned)
├── u_memory  (RAM.vhd)       --> Entidade RAM_8x256 síncrona (falling_edge)
└── u_lcd     (lcd_ctrl.vhd)  --> Controlador ST7066U 4-bit (50 MHz)
```

### 3.2 Diagrama Completo do Caminho de Dados

O diagrama de blocos a seguir representa o caminho de dados (*datapath*), os barramentos de 8 bits, os sinais de controle e a separação entre os dois domínios de clock (`clk` a $50\text{ MHz}$ e `clk_cpu` reduzido):

```text
                       +---------------------+
  clk (50 MHz) ------->|      clk_div        |---> clk_cpu (2 Hz / 50 Hz) --------+-------------------+
       |               +---------------------+           |                        |                   |
       |                                                 v                        v                   |
       |               +--------------------------------------------+      +--------------+           |
       |               |                CPU (CPU.vhd)               |      |  RAM_8x256   |           |
       |               |                                            |      |  (RAM.vhd)   |           |
       |  reset ------>|  +--------------------------------------+  |      |              |           |
       |  (SW0)        |  |   Unidade de Controle (FSM 4 st)     |  |      | [falling_    |           |
       |               |  |   PC | SP(254) | IR | MAR | MBR      |  |      |  edge(CLK)]  |           |
       |               |  |   operand_reg  | is_alu_op | we_reg  |  |      |              |           |
       |               |  |   FLAGS_REG [Z, N, OVF, EQ, GT, SM]  |  |      |              |           |
       |               |  +--------------------------------------+  |      |              |           |
       |               |            |                 ^             |      |              |           |
       |               |            v                 |             |      |              |           |
       |               |  +--------------+    +-------+----------+  |      |              |           |
       |               |  | Banco Regs   |    |  ALU (ALU.vhd)   |  |      |              |           |
       |               |  | Ra,Rb,Rc,Rd  |--->|  alu_a, alu_b,   |  |      |              |           |
       |               |  | (4 x 8 bits) |    |  cmd -> alu_r,   |  |      |              |           |
       |               |  +--------------+    |  6 Flags (comb.) |  |      |              |           |
       |               |                      +------------------+  |      |              |           |
       |               |                                            |      |              |           |
       |               |  ram_addr [7:0] (MAR) ---------------------|----->| ADDR         |           |
       |               |  ram_din  [7:0] (MBR) ---------------------|----->| DIN          |           |
       |               |  ram_we   (we_reg)    ---------------------|----->| WE           |           |
       |               |  ram_dout [7:0]       <--------------------|------| DOUT         |           |
       |               +--------------------------------------------+      |              |           |
       |                  |           |                   |                |  POS_255     |           |
       |                  | ir_out    | operand_out       | 6 Flags        +------+-------+           |
       |                  | [7:0]     | [7:0]             |                       |                   |
       |                  v           v                   v                       |                   |
       |               +------------------------------------+                     |                   |
       +-------------->|        lcd_ctrl (50 MHz)           |<--------------------+                   |
                       |  Sincronizador 2 estágios + Snap   |                                         |
                       |  Linha 1: Disassembly (IR + Op)    |            +-------------------------+  |
                       |  Linha 2: MEM[255] em BCD (0..255) |            |    LEDs (LD7..LD0)      |<-+
                       +------------------------------------+            | LD7: clk_cpu            |
                                         |                               | LD6..LD1: Z,N,OVF,EQ,   |
                                         v                               |           GT,SM         |
                          [lcd_e, lcd_rs, lcd_rw, sf_d(11:8), sf_ce0]    | LD0: '0' (livre)        |
                                                                         +-------------------------+
```

### 3.3 Sincronismo de Meio Ciclo entre CPU e Memória RAM

A memória `RAM_8x256` opera na **borda de descida (`falling_edge(CLK)`)**: tanto a gravação condicionada por `WE = '1'` quanto a atualização do endereço interno de leitura (`read_address <= ADDR`) ocorrem na transição de `'1'` para `'0'`, disponibilizando `DOUT` logo em seguida.

Por outro lado, toda a Unidade de Controle em `CPU.vhd` opera na **borda de subida (`rising_edge(clk)`)**. Essa oposição de fases produz um escalonamento determinístico de meio ciclo:

1. **Borda de subida do estado $k$:** a CPU deposita o endereço desejado em `MAR` (ligado a `ADDR`) e, nos casos de escrita, o dado em `MBR` (`DIN`) e `we_reg <= '1'`.
2. **Borda de descida do estado $k$ (meio ciclo depois):** a RAM registra `ADDR` em `read_address` — atualizando `DOUT` — ou grava `DIN` em `ram(ADDR)` caso `WE = '1'`.
3. **Borda de subida do estado $k + 1$:** o dado lido em `DOUT` já está estável para captura pela CPU, e eventuais gravações já foram concluídas.

Em decorrência desse sincronismo, não são necessários estados adicionais de espera (*wait states*) nem uma divisão de `DECODE` em dois ciclos: todas as 32 instruções da ISA — incluindo instruções de 2 bytes, acesso indireto (`ldr`/`str`) e operações de pilha (`push`/`pop`) — completam seu ciclo em exatamente **4 estados fixos**.

---

## 4. Descrição Detalhada das Unidades em VHDL

### 4.1 Unidade Lógica e Aritmética (`ALU.vhd`)

A entidade `alu` é um bloco puramente combinacional (sem entrada `clk`). Seu processo `p_alu_comb` possui lista de sensibilidade `(alu_a, alu_b, cmd)` e executa todas as operações aritméticas e lógicas do processador. Conforme a restrição arquitetural do projeto, instruções como `inc` e `dec` não utilizam somadores paralelos na UC; elas reutilizam a própria ALU com `alu_b = x"01"`.

#### Codificação interna do barramento `cmd`

| `cmd` | Constante VHDL | Operação | Instruções da ISA | `alu_b` fornecido pela UC | Regra da flag `overflow` |
| :---: | :--- | :--- | :--- | :--- | :--- |
| `0000` | `CMD_ADD` | Soma (`a_ext + b_ext`) | `add`, `inc` | `regs(ry)` ou `x"01"` | Bit 8 (`carry-out` do bit 7) |
| `0001` | `CMD_SUB` | Subtração (`a_ext - b_ext`) | `sub`, `dec` | `regs(ry)` ou `x"01"` | Bit 8 (`borrow`, igual a `'1'` se $A < B$) |
| `0010` | `CMD_AND` | `alu_a and alu_b` | `and` | `regs(ry)` | `'0'` |
| `0011` | `CMD_OR` | `alu_a or alu_b` | `or` | `regs(ry)` | `'0'` |
| `0100` | `CMD_NOT` | `not alu_a` | `not` | `x"00"` | `'0'` |
| `0101` | `CMD_XOR` | `alu_a xor alu_b` | `xor` | `regs(ry)` | `'0'` |
| `0110` | `CMD_ROL` | `alu_a(6 downto 0) & alu_a(7)` | `rol` | `x"00"` | `alu_a(7)` (bit deslocado à esquerda) |
| `0111` | `CMD_ROR` | `alu_a(0) & alu_a(7 downto 1)` | `ror` | `x"00"` | `alu_a(0)` (bit deslocado à direita) |
| `1000` | `CMD_LSL` | `alu_a(6 downto 0) & '0'` | `lsl` | `x"00"` | `alu_a(7)` (bit deslocado à esquerda) |
| `1001` | `CMD_LSR` | `'0' & alu_a(7 downto 1)` | `lsr` | `x"00"` | `alu_a(0)` (bit deslocado à direita) |

#### Aritmética em 9 bits (`unsigned`) e síntese livre de *latches*

Na soma e na subtração, os operandos de 8 bits são estendidos com um zero à esquerda para 9 bits (`'0' & unsigned(alu_a)` e `'0' & unsigned(alu_b)`). Em aritmética `unsigned` de 9 bits:

* Na soma $200 + 100 = 300 = \text{1\_0010\_1100}_2$, os 8 bits inferiores resultam em `0x2C` e o bit 8 (`'1'`) indica *carry-out* (`overflow = '1'`).
* Na subtração $3 - 5$, o resultado módulo $512$ é $510 = \text{1\_1111\_1110}_2$, produzindo `0xFE` com bit 8 igual a `'1'` (*borrow*, pois $A < B$).
* Não se utiliza extensão `signed` porque a replicação do bit de sinal alteraria o bit 8 (por exemplo, $-56 + 100 = 44$ resultaria em bit 8 nulo em vez de *carry*).

As demais flags são calculadas diretamente sobre o resultado e os operandos sem sinal:

* `zero`: `'1'` se `res_v = x"00"`, senão `'0'`.
* `negative`: `res_v(7)` (bit mais significativo do resultado).
* `equal`, `greater` e `smaller`: comparações `unsigned(alu_a) =`, `>` e `< unsigned(alu_b)`. Nas operações unárias lógicas (`not`, `rol`, `ror`, `lsl`, `lsr`), a UC fornece `alu_b = x"00"`.

O uso de variáveis internas (`a_ext`, `b_ext`, `arith_res`, `res_v`, `ovf_v`) com atribuições padrão antes do bloco `case`, somado à cláusula `when others`, garante cobertura exaustiva e impede a inferência acidental de *latches* pelo sintetizador XST.

### 4.2 Memória RAM Estática (`RAM.vhd`)

A entidade `RAM_8x256` preserva integralmente as seis portas especificadas no enunciado (`CLK`, `DIN`, `ADDR`, `WE`, `DOUT`, `POS_255`). A saída `POS_255` lê diretamente `ram(255)` de forma contínua, permitindo que o controlador do LCD exiba a porta de I/O sem interromper ou disputar os ciclos de leitura da CPU.

Na versão final do projeto, `RAM.vhd` define três constantes do tipo `RAM_t` (array de 256 bytes) correspondentes a três programas completos de teste e demonstração:

* **`fibonacci_ram`:** calcula e exibe a sequência de Fibonacci de 8 bits (`0` a `233`), interrompendo via flag `OVERFLOW`.
* **`isa_ram`:** bateria de validação de cobertura da ISA, testando aritmética, pilha, endereçamento indireto, lógica bit a bit, deslocamentos, `nop`, opcode não usado e saltos.
* **`final_ram`:** implementação completa de `trabalho_final.asm` (ordenação por seleção de um vetor de 10 bytes, chamadas de sub-rotina via pilha e contador de *carry*).

A seleção do programa carregado na síntese ou na simulação exige apenas a edição de uma linha:

```vhdl
-- fibonacci_ram; isa_ram; final_ram
signal ram : RAM_t := final_ram;
```

Para o carregamento de um programa distinto, basta adicionar um novo signal do tipo `RAM_t` com seu respectivo código, substituir o valor inicial de `ram` pelo vetor gerado pelo montador e ressintetizar o bitstream.

### 4.3 Unidade Central de Processamento (`CPU.vhd`)

A entidade `cpu` instancia internamente `u_alu` e implementa, em um único processo síncrono (`p_control_unit`) sensível a `rising_edge(clk)`, os registradores, os flip-flops das 6 flags e a FSM de controle.

Aspectos críticos da implementação:

* **Sinal de controle `is_alu_op`:** ativado no estado `DECODE` exclusivamente quando o par `(opcode, func)` corresponde a uma das 12 instruções válidas da ALU. No estado `EXECUTE`, apenas se `is_alu_op = '1'` o resultado `alu_r` é gravado em `regs(rx_idx)` e as 6 flags são capturadas nos flip-flops internos. Opcodes inválidos com bit 7 nulo (como `0010 Rx 10`, `0010 Rx 11` e `0101 Rx 01/10/11`) mantêm `is_alu_op = '0'`, caem no ramo `when others` do `EXECUTE` e comportam-se exatamente como `nop`, sem corromper registradores ou flags.
* **Reset síncrono completo:** enquanto `reset = '1'`, todos os registradores de propósito geral, `pc`, `ir`, `mar`, `mbr`, `operand_reg`, `we_reg`, `is_alu_op` e os 6 flip-flops de flags são zerados; `sp` recebe `to_unsigned(254, 8)` (`0xFE`) e `state` retorna a `FETCH`. Como `mar` fica em `0x00`, a RAM já posiciona o byte `MEM[0]` em `ram_dout` antes mesmo da liberação do reset.
* **Portas de observabilidade:** além da interface com a RAM, `cpu` expõe `ir_out`, `operand_out`, `pc_out` e as seis flags registradas (`flag_zero` a `flag_smaller`) para alimentar diretamente o controlador do LCD, os LEDs e os *testbenches*.

### 4.4 Divisor de Clock (`clk_div.vhd`)

O oscilador da Spartan-3E opera a $f_{\text{in}} = 50\text{ MHz}$ ($T_{\text{in}} = 20\text{ ns}$). Como cada instrução da CPU demanda exatamente 4 ciclos de `clk_cpu`, a frequência de saída necessária para obter $2,0\text{ s}$ por instrução completa é:

$$
f_{\text{cpu}} = \frac{4\text{ ciclos}}{2,0\text{ s}} = 2\text{ Hz} \implies T_{\text{cpu}} = 0,5\text{ s}
$$

A relação entre a frequência gerada e o parâmetro genérico `HALF_PERIOD_TICKS` é dada por:

$$
f_{\text{out}} = \frac{f_{\text{in}}}{2 \cdot \text{HALF\_PERIOD\_TICKS}}
$$

O módulo `clk_div` suporta três regimes de operação mediante simples ajuste de `CLK_DIV_HALF_TICKS` no `main.vhd` ou nos *testbenches*:

| Regime de Uso | `HALF_PERIOD_TICKS` | Frequência `clk_cpu` | Duração por Estado | Duração por Instrução |
| :--- | :---: | :---: | :---: | :---: |
| Demonstração passo a passo (padrão) | `12_500_000` | $2\text{ Hz}$ | $0,5\text{ s}$ | $2,0\text{ s}$ |
| Execução acelerada (`final_ram`) | `500_000` | $50\text{ Hz}$ | $20\text{ ms}$ | $80\text{ ms}$ |
| Simulação no ISim (`tb_main`) | `2` | $12,5\text{ MHz}$ | $80\text{ ns}$ | $320\text{ ns}$ |

O divisor não depende do sinal `reset` da CPU, garantindo que `clk_cpu` permaneça ativo enquanto a chave de reset estiver acionada e assegurando a efetivação do reset síncrono na CPU.

### 4.5 Controlador do Display LCD (`lcd_ctrl.vhd`)

O módulo `lcd_ctrl` opera diretamente a $50\text{ MHz}$ e unifica a sequência de inicialização do controlador ST7066U (modo de 4 bits compartilhado com a StrataFlash, mantendo `sf_ce0 <= '1'` e `lcd_rw <= '0'`) com um ciclo contínuo de atualização das duas linhas do display:

1. **Sequência de inicialização (`POWER_WAIT` a `INIT_POST`):** após aguardar $15\text{ ms}$ (`750_000` ciclos), envia a tabela `INIT_TABLE` de 12 nibbles com temporização compatível com o *datasheet* da placa: três pulsos `0011`, entrada em modo 4 bits (`0010`), `Function Set` (`0x28` — 2 linhas, matriz $5\times 8$), `Entry Mode Set` (`0x06` — incremento automático), `Display On / Cursor Off` (`0x0C`) e `Clear Display` (`0x01`, com espera de $1,64\text{ ms}$).
2. **Cruzamento de domínios de clock e *snapshot* atômico:** os barramentos `ir_in`, `operand_in` e `pos_255_in` originam-se no domínio de `clk_cpu` e atravessam um sincronizador de dois estágios (`sync1`/`sync2`) em $50\text{ MHz}$ para mitigação de metaestabilidade. No estado `REFRESH_SNAPSHOT`, uma captura coerente (`ir_snap`, `op_snap`, `pos_snap`) é congelada durante toda a varredura dos 34 bytes da tela, evitando a exibição de linhas parcialmente misturadas entre duas instruções consecutivas.
3. **Decodificação da Linha 1 (`format_line1`):** função combinacional que converte `(ir_snap, op_snap)` em 16 bytes ASCII representando o sigla exata da instrução, os registradores (`Ra`..`Rd`) e, nos casos de `LDI`, `ST` e `JMP`, o operando hexadecimal formatado por `hex_to_ascii` (ex.: `LDI Ra, 0x0F`, `ADD Rc, Rb`, `HALT`). Opcodes não usados são renderizados como `NOP`.
4. **Conversão binário-decimal da Linha 2 (`format_line2` e `byte_to_bcd`):** implementa o algoritmo **Double Dabble** (*shift-and-add-3*) em 8 iterações sobre um registrador de 20 bits para converter `pos_snap` (`0..255`) em três dígitos BCD (centena, dezena e unidade), prefixados com `"0011"` para obtenção dos códigos ASCII `'0'` a `'9'` no formato `MEM[255] DDD`.
5. **Varredura contínua (`SEND_SETUP` a `SEND_POST`):** percorre o índice `refresh_idx` de `0` a `33`: envia o comando `0x80` (`RS = '0'`, início da Linha 1), os 16 caracteres da Linha 1 (`RS = '1'`), o comando `0xC0` (`RS = '0'`, início da Linha 2) e os 16 caracteres da Linha 2 (`RS = '1'`). Cada byte é partido em *nibble* alto (`nibble_sel = '0'`, intervalo de $1\,\mu\text{s}$ / 50 ciclos) e *nibble* baixo (`nibble_sel = '1'`, intervalo de $40\,\mu\text{s}$ / 2.000 ciclos), com tempo de *setup* de $40\text{ ns}$ (`SEND_HOLD`) e pulso `LCD_E` de $240\text{ ns}$ (`12` ciclos).
6. **Parâmetro `SIM_MODE`:** quando `false` (síntese na placa), utiliza os atrasos físicos reais; quando `true` (simulação no ISim), reduz as esperas para 2 ciclos via função `sim_ticks`, permitindo validar múltiplas varreduras completas da tela em poucos microssegundos.

### 4.6 Módulo Principal (`main.vhd`) e Pinagem (`main.ucf`)

A entidade `main` interliga `u_clk_div`, `u_cpu`, `u_memory` e `u_lcd` e mapeia os sinais externos aos pinos da FPGA Spartan-3E definidos em `main.ucf`:

| Sinal em `main.vhd` | Pino(s) FPGA (`xc3s500e-4fg320`) | Padrão Elétrico | Recurso Físico na Placa |
| :--- | :--- | :--- | :--- |
| `clk` | `C9` | `LVCMOS33` | Oscilador interno de $50\text{ MHz}$ |
| `reset` | `L13` | `LVTTL \| PULLUP` | Chave deslizante `SW0` (reset ativo em nível alto) |
| `led(7 downto 0)` | `F9, E9, D11, C11, F11, E11, E12, F12` | `LVTTL \| SLOW \| DRIVE=8` | LEDs `LD7` até `LD0` |
| `lcd_e`, `lcd_rs`, `lcd_rw` | `M18`, `L18`, `L17` | `LVCMOS33 \| SLOW \| DRIVE=4` | Sinais de controle do display LCD |
| `sf_d(11 downto 8)` | `M15`, `P17`, `R16`, `R15` | `LVCMOS33 \| SLOW \| DRIVE=4` | Barramento de dados 4-bit do LCD |
| `sf_ce0` | `D16` | `LVCMOS33 \| SLOW \| DRIVE=4` | *Chip Enable* da StrataFlash (fixo em `'1'`) |

---

## 5. Máquina de Estados da Unidade de Controle (UC)

### 5.1 Diagrama de Transição de Estados

A máquina de estados da UC (`fsm_state_t`) possui quatro estados fixos percorridos ciclicamente a cada borda de subida de `clk_cpu`:

```text
                   (reset = '1' em qualquer estado)
     +----------------------------------------------------------+
     |                                                          v
     |     +---------+     +-----------+     +----------+     +---------+
     +-----|  WRITE  |<----|  EXECUTE  |<----|  DECODE  |<----|  FETCH  |
           +---------+     +-----------+     +----------+     +---------+
                |                                                  ^
                +--------------------------------------------------+
```

### 5.2 Micro-operações por Estado e Grupo de Instruções

A tabela abaixo especifica todas as transferências entre registradores (*RTL micro-operations*) em cada estado da FSM e o comportamento correspondente da memória RAM na borda de descida imediatamente posterior:

| Estado | Ações na Borda de Subida de `clk_cpu` (CPU) | Ação na Borda de Descida Seguinte (RAM) |
| :--- | :--- | :--- |
| **`FETCH`** | `ir <= ram_dout`; `mar <= std_logic_vector(pc + 1)` (pré-busca especulativa do 2º byte); `we_reg <= '0'`; `state <= DECODE`. | Registra `ADDR = PC + 1` e coloca `MEM[PC + 1]` em `ram_dout`. |
| **`DECODE`** | Zera `is_alu_op` e `we_reg`; decodifica `ir`:<br>• **ALU 2 operandos (`add`, `sub`, `and`, `or`, `xor`):** `alu_a <= regs(Rx)`, `alu_b <= regs(Ry)`, `alu_cmd <= CMD_*`, `is_alu_op <= '1'`.<br>• **`inc` / `dec`:** `alu_a <= regs(Rx)`, `alu_b <= x"01"`, `alu_cmd <= CMD_ADD/CMD_SUB`, `is_alu_op <= '1'`.<br>• **ALU 1 operando lógico (`not`, `rol`, `ror`, `lsl`, `lsr`):** `alu_a <= regs(Rx)`, `alu_b <= x"00"`, `alu_cmd <= CMD_*`, `is_alu_op <= '1'`.<br>• **`push Rx`:** `mar <= SP`, `mbr <= regs(Rx)`.<br>• **`pop Rx`:** `mar <= SP + 1`.<br>• **`st Rx, ADDR`:** `mar <= ram_dout`, `mbr <= regs(Rx)`, `operand_reg <= ram_dout`.<br>• **`ldi Rx, IMM` / `jmp ADDR`:** `mbr <= ram_dout`, `operand_reg <= ram_dout`.<br>• **`ldr Rx, [Ry]`:** `mar <= regs(Ry)`.<br>• **`str Rx, [Ry]`:** `mar <= regs(Ry)`, `mbr <= regs(Rx)`.<br>• **`mov`, `jmpr`, branches, `nop`, `halt`, inválidos:** sem preparação de memória/ALU.<br>Transição: `state <= EXECUTE`. | • Para `pop`: coloca `MEM[SP + 1]` em `ram_dout`.<br>• Para `ldr`: coloca `MEM[Ry]` em `ram_dout`.<br>• Para as demais instruções, `WE = '0'` impede qualquer gravação. |
| **`EXECUTE`** | Efetiva a operação e define o próximo `pc`:<br>• **ALU válida (`is_alu_op = '1'`):** `regs(Rx) <= alu_r`; grava as 6 flags em `flag_*_reg`; `pc <= pc + 1`.<br>• **`push Rx`:** `we_reg <= '1'`, `sp <= sp - 1`, `pc <= pc + 1`.<br>• **`pop Rx`:** `regs(Rx) <= ram_dout`, `sp <= sp + 1`, `pc <= pc + 1`.<br>• **`st Rx, ADDR`:** `we_reg <= '1'`, `pc <= pc + 2`.<br>• **`ldi Rx, IMM`:** `regs(Rx) <= mbr`, `pc <= pc + 2`.<br>• **`ldr Rx, [Ry]`:** `regs(Rx) <= ram_dout`, `pc <= pc + 1`.<br>• **`str Rx, [Ry]`:** `we_reg <= '1'`, `pc <= pc + 1`.<br>• **`mov Rx, Ry`:** `regs(Rx) <= regs(Ry)`, `pc <= pc + 1`.<br>• **`jmp ADDR`:** `pc <= unsigned(mbr)`.<br>• **`jmpr Rx`:** `pc <= unsigned(regs(Rx))`.<br>• **Branches (`bz`..`bneg`):** se flag satisfeita, `pc <= unsigned(regs(Rx))`; senão `pc <= pc + 1`.<br>• **`halt` (`0xFF`):** `pc <= pc`.<br>• **`nop` ou opcode não usado:** `pc <= pc + 1`.<br>Transição: `state <= WRITE`. | • Para `push`, `st` e `str` (`WE = '1'`): **grava `MBR` em `ram(MAR)`**.<br>• Para as demais instruções (`WE = '0'`), nenhuma escrita ocorre. |
| **`WRITE`** | Desativa escrita (`we_reg <= '0'`), aponta `mar <= std_logic_vector(pc)` e retorna para `FETCH`. | Registra `ADDR = PC` e deixa o opcode da próxima instrução pronto em `ram_dout` para o próximo `FETCH`. |

### 5.3 Rastreamento Ciclo a Ciclo de Instruções Representativas

Para evidenciar a ausência de conflitos de temporização com a RAM síncrona, a tabela a seguir detalha quatro instruções representativas (1 byte ALU, 2 bytes imediato, escrita direta em `0xFF` e desempilhamento):

| Instrução | Estado 1 (`FETCH`) | Estado 2 (`DECODE`) | Estado 3 (`EXECUTE`) | Estado 4 (`WRITE`) |
| :--- | :--- | :--- | :--- | :--- |
| **`add Rc, Rb`** | `ir <= 0x09`, `mar <= pc+1` | `alu_a <= Rc`, `alu_b <= Rb`, `alu_cmd <= 0000`, `is_alu_op <= '1'` | `Rc <= alu_r`, `FLAGS <= alu_flags`, `pc <= pc+1` | `we_reg <= '0'`, `mar <= pc` |
| **`ldi Ra, 0x0F`** | `ir <= 0x83`, `mar <= pc+1` (descida lê `0x0F`) | `mbr <= 0x0F`, `operand_reg <= 0x0F` | `Ra <= 0x0F`, `pc <= pc+2` | `we_reg <= '0'`, `mar <= pc` |
| **`st Ra, 0xFF`** | `ir <= 0x82`, `mar <= pc+1` (descida lê `0xFF`) | `mar <= 0xFF`, `mbr <= Ra`, `operand_reg <= 0xFF` | `we_reg <= '1'`, `pc <= pc+2` (descida grava `MEM[255]`) | `we_reg <= '0'`, `mar <= pc` |
| **`pop Rc`** | `ir <= 0x89`, `mar <= pc+1` | `mar <= sp+1` (descida lê `MEM[sp+1]`) | `Rc <= ram_dout`, `sp <= sp+1`, `pc <= pc+1` | `we_reg <= '0'`, `mar <= pc` |

---

## 6. Interface com o Usuário (LEDs, Display LCD e Reset)

### 6.1 Mapeamento dos LEDs de Clock e Flags

O vetor `led(7 downto 0)` em `main.vhd` reflete o clock lento da CPU e as seis flags armazenadas nos flip-flops da UC, seguindo a especificação textual da Seção 3.1 do enunciado:

| LED Físico | Bit em `led` | Pino FPGA | Sinal Exibido | Comportamento |
| :---: | :---: | :---: | :--- | :--- |
| `LD7` | `led(7)` | `F9` | `clk_cpu` | Alterna a cada meio ciclo da CPU (4 pulsos completos por instrução) |
| `LD6` | `led(6)` | `E9` | `flag_zero` | Aceso quando o resultado da última instrução da ALU foi `0x00` |
| `LD5` | `led(5)` | `D11` | `flag_negative` | Aceso quando o bit 7 do último resultado da ALU foi `'1'` |
| `LD4` | `led(4)` | `C11` | `flag_overflow` | Aceso em caso de *carry* (`add`/`inc`), *borrow* (`sub`/`dec`) ou bit deslocado `'1'` (`rol`/`ror`/`lsl`/`lsr`) |
| `LD3` | `led(3)` | `F11` | `flag_equal` | Aceso quando $A = B$ na última instrução da ALU |
| `LD2` | `led(2)` | `E11` | `flag_greater` | Aceso quando $A > B$ (*unsigned*) na última instrução da ALU |
| `LD1` | `led(1)` | `E12` | `flag_smaller` | Aceso quando $A < B$ (*unsigned*) na última instrução da ALU |
| `LD0` | `led(0)` | `F12` | `'0'` | Livre (permanentemente apagado) |

Conforme observado na comparação entre o texto e a fotografia de referência do enunciado, `main.vhd` mantém comentada a atribuição alternativa que deixa `LD6` livre e desloca as flags para `LD5..LD0`, possibilitando ajuste imediato caso desejado.

### 6.2 Exibição Dinâmica no Display LCD 16x2

O controlador `lcd_ctrl` mantém o display permanentemente sincronizado com o estado interno do processador a $50\text{ MHz}$:

* **Linha 1 (`0x80`):** sigla em Assembly da instrução contida em `IR`, acompanhado dos registradores decodificados e, nas instruções de 2 bytes (`LDI`, `ST`, `JMP`), do operando em hexadecimal (`0x__`). Exemplo: `LDI Ra, 0x0F`, `ADD Rc, Rb`, `BCS Rd`, `HALT`.
* **Linha 2 (`0xC0`):** representação decimal sem sinal de três dígitos do conteúdo da posição `MEM[255]` (`POS_255`), no formato `MEM[255] DDD` (por exemplo, `MEM[255] 233`).

Durante o estado `FETCH` de uma instrução de 2 bytes, o registrador `IR` recebe o novo opcode antes de o segundo byte ser capturado no estado `DECODE`; assim, nos primeiros $0,5\text{ s}$ (a $2\text{ Hz}$), a nova sigla é exibida temporariamente com o operando anterior e passa a exibir o novo operando nos $1,5\text{ s}$ restantes do ciclo.

### 6.3 Inicialização e Reset Síncrono por Chave Física

O sinal `reset` é mapeado na chave deslizante `SW0` (`L13`), em conformidade com o requisito de não utilizar botão de pressão. Por ser síncrono a `clk_cpu`, recomenda-se manter `SW0` em nível alto por pelo menos um ciclo completo de `clk_cpu` (cerca de $1\text{ s}$ a $2\text{ Hz}$, observando duas piscadas de `LD7`) antes de liberá-la. Durante o estado de reset, `IR` permanece zerado (`0x00`), fazendo o LCD exibir `ADD Ra, Ra` até a primeira transição de `FETCH` após o desligamento da chave. O reset reinicializa a CPU, mas não apaga dados previamente gravados na RAM (incluindo `MEM[255]`), os quais são sobrescritos normalmente quando o programa reinicia sua execução.

---

## 7. Programas em Assembly e Análise de Execução

O arquivo `RAM.vhd` reúne três programas distintos, permitindo validar desde a demonstração didática passo a passo até a cobertura exaustiva de instruções e a execução de algoritmos completos com chamadas de sub-rotina via pilha.

### 7.1 Programa Demonstrativo: Sequência de Fibonacci (`fibonacci_ram`)

O programa calcula iterativamente os termos da sequência de Fibonacci que cabem em 8 bits sem sinal ($0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233$), exibindo cada termo em `MEM[255]`. Quando a soma $144 + 233 = 377$ ultrapassa $255$, a flag `OVERFLOW` acende; as instruções `mov` subsequentes preservam essa flag, permitindo que `bcs Rd` desvie para a exibição do último termo válido (`233`) e finalize em `halt`.

```assembly
; Programa: Sequência de Fibonacci de 8 bits (fibonacci_ram)
; Registradores: Ra = F_n, Rb = F_{n+1}, Rc = acumulador temporário, Rd = endereço de saída (0x0F)

0x00: 10000011  00000000   ldi Ra, 0x00   ; Ra <- 0 (F_0)
0x02: 10000111  00000001   ldi Rb, 0x01   ; Rb <- 1 (F_1)
0x04: 10001111  00001111   ldi Rd, 0x0F   ; Rd <- 0x0F (endereço do rótulo DONE)

LOOP:
0x06: 10000010  11111111   st  Ra, 0xFF   ; MEM[255] <- Ra (exibe F_n no LCD Linha 2)
0x08: 10111000             mov Rc, Ra     ; Rc <- F_n
0x09: 00001001             add Rc, Rb     ; Rc <- F_n + F_{n+1}; atualiza todas as 6 flags
0x0A: 10110001             mov Ra, Rb     ; Ra <- F_{n+1} (não altera flags)
0x0B: 10110110             mov Rb, Rc     ; Rb <- F_n + F_{n+1} (não altera flags)
0x0C: 11011100             bcs Rd         ; Se OVERFLOW = 1, salta para DONE (0x0F)
0x0D: 11000000  00000110   jmp 0x06       ; Repete LOOP

DONE:
0x0F: 10000010  11111111   st  Ra, 0xFF   ; MEM[255] <- 233 (exibe último termo válido)
0x11: 11111111             halt           ; Trava o processador (PC <- PC)
```

### 7.2 Tabela Passo a Passo da Execução (Fibonacci)

A tabela seguinte reproduz o formato solicitado para a apresentação (Seção 4.2 do enunciado), detalhando as duas primeiras iterações completas (evidenciando a troca entre `SM` e `EQ` e a preservação de flags em `MOV`/`BCS`/`JMP`), os marcos das iterações intermediárias até o acendimento de `NEGATIVE` e o ciclo final completo até `HALT` (totalizando 95 passos, ou $188\text{ s}$ até alcançar `HALT` a $2,0\text{ s}$ por instrução):

| Passo | `PC` | LCD Linha 1 | `Z` | `N` | `OVF` | `EQ` | `GT` | `SM` | `MEM[255]` | Observação |
| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| 1 | `0x00` | `LDI Ra, 0x00` | 0 | 0 | 0 | 0 | 0 | 0 | `000` | $Ra \leftarrow 0$ |
| 2 | `0x02` | `LDI Rb, 0x01` | 0 | 0 | 0 | 0 | 0 | 0 | `000` | $Rb \leftarrow 1$ |
| 3 | `0x04` | `LDI Rd, 0x0F` | 0 | 0 | 0 | 0 | 0 | 0 | `000` | $Rd \leftarrow \text{0x0F}$ |
| 4 | `0x06` | `ST Ra, 0xFF` | 0 | 0 | 0 | 0 | 0 | 0 | `000` | Exibe $F_0 = 0$ |
| 5 | `0x08` | `MOV Rc, Ra` | 0 | 0 | 0 | 0 | 0 | 0 | `000` | $Rc \leftarrow 0$ |
| 6 | `0x09` | `ADD Rc, Rb` | 0 | 0 | 0 | 0 | 0 | 1 | `000` | $0 + 1 = 1$ ($0 < 1 \Rightarrow SM=1$) |
| 7 | `0x0A` | `MOV Ra, Rb` | 0 | 0 | 0 | 0 | 0 | 1 | `000` | $Ra \leftarrow 1$ (flags preservadas) |
| 8 | `0x0B` | `MOV Rb, Rc` | 0 | 0 | 0 | 0 | 0 | 1 | `000` | $Rb \leftarrow 1$ (flags preservadas) |
| 9 | `0x0C` | `BCS Rd` | 0 | 0 | 0 | 0 | 0 | 1 | `000` | $OVF = 0$: não salta |
| 10 | `0x0D` | `JMP 0x06` | 0 | 0 | 0 | 0 | 0 | 1 | `000` | Retorna para `0x06` |
| 11 | `0x06` | `ST Ra, 0xFF` | 0 | 0 | 0 | 0 | 0 | 1 | `001` | Exibe $F_1 = 1$ |
| 12 | `0x08` | `MOV Rc, Ra` | 0 | 0 | 0 | 0 | 0 | 1 | `001` | $Rc \leftarrow 1$ |
| 13 | `0x09` | `ADD Rc, Rb` | 0 | 0 | 0 | 1 | 0 | 0 | `001` | $1 + 1 = 2$ ($1 = 1 \Rightarrow EQ=1, SM=0$) |
| 14 | `0x0A` | `MOV Ra, Rb` | 0 | 0 | 0 | 1 | 0 | 0 | `001` | $Ra \leftarrow 1$ |
| 15 | `0x0B` | `MOV Rb, Rc` | 0 | 0 | 0 | 1 | 0 | 0 | `001` | $Rb \leftarrow 2$ |
| 16 | `0x0C` | `BCS Rd` | 0 | 0 | 0 | 1 | 0 | 0 | `001` | $OVF = 0$: não salta |
| 17 | `0x0D` | `JMP 0x06` | 0 | 0 | 0 | 1 | 0 | 0 | `001` | Retorna para `0x06` |
| 18–24 | `0x06`–`0x0D` | Iteração 3 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `001` | Exibe $F_2 = 1$; $1 + 2 = 3$ |
| 25–31 | `0x06`–`0x0D` | Iteração 4 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `002` | Exibe $F_3 = 2$; $2 + 3 = 5$ |
| 32–38 | `0x06`–`0x0D` | Iteração 5 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `003` | Exibe $F_4 = 3$; $3 + 5 = 8$ |
| 39–45 | `0x06`–`0x0D` | Iteração 6 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `005` | Exibe $F_5 = 5$; $5 + 8 = 13$ |
| 46–52 | `0x06`–`0x0D` | Iteração 7 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `008` | Exibe $F_6 = 8$; $8 + 13 = 21$ |
| 53–59 | `0x06`–`0x0D` | Iteração 8 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `013` | Exibe $F_7 = 13$; $13 + 21 = 34$ |
| 60–66 | `0x06`–`0x0D` | Iteração 9 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `021` | Exibe $F_8 = 21$; $21 + 34 = 55$ |
| 67–73 | `0x06`–`0x0D` | Iteração 10 (7 inst.) | 0 | 0 | 0 | 0 | 0 | 1 | `034` | Exibe $F_9 = 34$; $34 + 55 = 89$ (`0x59`) |
| 74–80 | `0x06`–`0x0D` | Iteração 11 (7 inst.) | 0 | 1 | 0 | 0 | 0 | 1 | `055` | Exibe $F_{10} = 55$; $55 + 89 = 144$ (`0x90`, $N=1$) |
| 81–87 | `0x06`–`0x0D` | Iteração 12 (7 inst.) | 0 | 1 | 0 | 0 | 0 | 1 | `089` | Exibe $F_{11} = 89$; $89 + 144 = 233$ (`0xE9`, $N=1$) |
| 88 | `0x06` | `ST Ra, 0xFF` | 0 | 1 | 0 | 0 | 0 | 1 | `144` | Exibe $F_{12} = 144$ |
| 89 | `0x08` | `MOV Rc, Ra` | 0 | 1 | 0 | 0 | 0 | 1 | `144` | $Rc \leftarrow 144$ |
| 90 | `0x09` | `ADD Rc, Rb` | 0 | 0 | 1 | 0 | 0 | 1 | `144` | $144 + 233 = 377$ (`0x179`): $R=\text{0x79}$, $N=0$, $OVF=1$ |
| 91 | `0x0A` | `MOV Ra, Rb` | 0 | 0 | 1 | 0 | 0 | 1 | `144` | $Ra \leftarrow 233$ (flags preservadas) |
| 92 | `0x0B` | `MOV Rb, Rc` | 0 | 0 | 1 | 0 | 0 | 1 | `144` | $Rb \leftarrow 121$ (flags preservadas) |
| 93 | `0x0C` | `BCS Rd` | 0 | 0 | 1 | 0 | 0 | 1 | `144` | $OVF = 1$: salta para `0x0F` |
| 94 | `0x0F` | `ST Ra, 0xFF` | 0 | 0 | 1 | 0 | 0 | 1 | `233` | Exibe $F_{13} = 233$ (último termo de 8 bits) |
| 95 | `0x11` | `HALT` | 0 | 0 | 1 | 0 | 0 | 1 | `233` | Execução encerrada ($PC$ permanece em `0x11`) |

### 7.3 Programa de Cobertura da ISA (`isa_ram`)

O programa `isa_ram` (endereços `0x00` a `0x44`) foi projetado especificamente para validar o conjunto de instruções no *testbench* `tb_cpu.vhd`, produzindo quatro marcos verificáveis em `MEM[255]`:

1. **Marco 1 (`MEM[255] = 0x0F` / `15`):** testa `ldi`, `add` ($10 + 5 = 15$), `st`, `sub`, `inc` e `dec`.
2. **Marco 2 (`MEM[255] = 0x0B` / `11`):** valida o gerenciamento de pilha (`push` em `MEM[254]` com decremento de `SP` para `253`, seguido de `pop` restaurando `SP = 254`), `mov` e acesso indireto à RAM (`str` e `ldr` no endereço `200`).
3. **Marco 3 (`MEM[255] = 0x1E` / `30`):** testa operações lógicas (`and`, `or`, `not`, `xor`), `nop`, o opcode não usado `00100010` (confirmando que não altera flags nem registradores), `bz`, as quatro operações de rotação/deslocamento (`rol`, `ror`, `lsl`, `lsr`), `bcs` e um laço de multiplicação por somas sucessivas ($3 \times 10 = 30$) controlado por `dec` e `bnz`.
4. **Marco 4 (`MEM[255] = 0x2A` / `42`):** valida os saltos incondicionais `jmp` e `jmpr` antes de encerrar em `halt` no endereço `0x44`.

### 7.4 Programa Completo: Ordenação por Seleção e Contador de Carry (`final_ram`)

O programa `final_ram` (montado a partir de `trabalho_final.asm`, ocupando os endereços `0x00` a `0xA0`) corresponde ao teste integrado de alta complexidade carregado por padrão em `RAM.vhd`. Ele exercita simultaneamente laços aninhados, manipulação de ponteiros em RAM, chamadas e retornos de sub-rotinas usando a pilha (`push` do endereço de retorno + `pop`/`jmpr`) e todas as flags principais da ALU.

#### Mapa de dados em memória

* **`0x00`–`0x01`:** salto inicial `jmp 32` (`@preinit`), desviando da região de dados.
* **`0x02`–`0x0B` (vetor de 10 bytes):** `[133, 122, 255, 33, 77, 99, 103, 200, 5, 25]`.
* **`0x0C`–`0x11` (variáveis de estado):** `actual_idx` (`12`), `actual_addr` (`13`), `actual_value` (`14`), `last_addr` (`15`), `last_value` (`16`) e `first_print` (`17`, inicializada em `1`).

#### Fluxo lógico de execução

1. **Inicialização (`preinit`, `0x20`):** grava o ponteiro base do vetor (`2`) em `actual_idx` (`MEM[12]`) e salta para `init_print_vector` (`0x72`).
2. **Exibição do vetor original (`print_vector`, `0x72`–`0x92`):** percorre os endereços `2` a `11`, carregando cada elemento em `Ra` e invocando a sub-rotina `printlcd` (`0x3A`) por meio de `push rb` (endereço de retorno `125`) + `jmp 58`. Ao final dos 10 elementos (`xor rc, rd` + `beq` quando `rd = 12`), a rotina `notfirstprint` (`0x85`) salva `Ra` e `Rb` na pilha, decrementa `first_print` de `1` para `0` (ativando `ZERO = 1`), restaura `Rb` e `Ra` sem alterar as flags e desvia via `bz` para `start` (`0x27`).
3. **Ordenação por seleção (*Selection Sort*, `0x27`–`0x71`):** para cada posição `actual_idx`, assume o elemento atual como mínimo temporário, registra seu endereço e valor em `last_addr`/`last_value` e o exibe no LCD. O laço interno (`incidx`, `0x3F`) varre o restante do vetor comparando `MEM[rd]` com o mínimo corrente em `Ra` por meio de `xor rb, ra` seguida de `blt` (aproveitando o fato de a ALU calcular `SMALLER` diretamente entre os operandos `A` e `B` em qualquer instrução lógica). Sempre que encontra elemento menor, atualiza o mínimo em `savemin` (`0x4D`). Ao atingir o fim do vetor (`end_vector`, `0x53`), incrementa `actual_idx` e efetua a troca na rotina `swap` (`0x62`), repetindo até `actual_idx = 12`.
4. **Contador de *carry* (`count_carry`, `0x93`–`0x9F`):** inicializa `Ra = 0` e `Rb = 2` e executa `add Ra, Rb` em laço exibindo os valores pares (`2, 4, 6, ..., 254, 0`) em `MEM[255]`. Quando a soma $254 + 2$ gera estouro de 8 bits (`OVERFLOW = 1`), `bcs` desvia novamente para `init_print_vector` (`0x72`).
5. **Exibição do vetor ordenado e encerramento (`0x72`–`0xA0`):** percorre novamente o vetor já ordenado em ordem crescente — **`[5, 25, 33, 77, 99, 103, 122, 133, 200, 255]`** — exibindo cada valor no LCD. Em `notfirstprint`, `first_print` é decrementado de `0` para `255` (`ZERO = 0`); o desvio `bz` não é tomado e `jmp 160` conduz à instrução `halt` (`0xA0`).

Devido ao volume elevado de instruções executadas durante a ordenação quadrática e a contagem até o estouro, o comentário em `main.vhd` registra a opção `CLK_DIV_HALF_TICKS := 500_000` ($50\text{ Hz}$, $80\text{ ms}$ por instrução), permitindo acompanhar toda a execução de `final_ram` em hardware em tempo hábil.

---

## 8. Verificação, Simulação e Testes em Hardware

### 8.1 Estratégia de Verificação Modular no ISim

A validação do projeto foi estruturada de forma incremental (*bottom-up*) utilizando quatro *testbenches* auto-verificáveis em VHDL no simulador **ISim**, nos quais cláusulas `assert` conferem automaticamente resultados, flags, temporização e protocolo de comunicação com o LCD.

### 8.2 Detalhamento dos Testbenches

| Testbench | Módulos Sob Teste | Pré-requisito em `RAM.vhd` | Cobertura Validada | Critério de Aprovação no Console ISim |
| :--- | :--- | :--- | :--- | :--- |
| **`tb_alu.vhd`** | `alu` | Não utiliza RAM | 24 casos cobrindo `ADD`/`INC`, `SUB`/`DEC` (*carry*, *borrow*, *wrap-around*), lógica bit a bit, `ROL`/`ROR`/`LSL`/`LSR` com `ALU_B = 0x00` e `CMD` inválido | `ALL ALU TESTS PASSED SUCCESSFULLY.` |
| **`tb_cpu.vhd`** | `cpu` + `RAM_8x256` | `ram := isa_ram` | Execução completa de `isa_ram`, conferência sequencial dos 4 marcos em `POS_255` (`0x0F`, `0x0B`, `0x1E`, `0x2A`), retenção de `halt` em `0x44` por 12 ciclos e reinicialização via `reset` | `ALL CPU+RAM TESTS PASSED SUCCESSFULLY.` |
| **`tb_peripherals.vhd`** | `clk_div` + `lcd_ctrl` | Não utiliza RAM | Razão de divisão de `clk_div` (`HALF_PERIOD_TICKS => 4`), 12 nibbles de inicialização com `LCD_RS = '0'`, comandos `0x80`/`0xC0` e reconstrução nibble a nibble das strings `"LDI Ra, 0x64"`/`"MEM[255] 028"` e `"HALT"`/`"MEM[255] 255"` | `ALL PERIPHERAL (CLK_DIV + LCD) TESTS PASSED SUCCESSFULLY.` |
| **`tb_main.vhd`** | `main` completo (`clk_div`, `cpu`, `RAM`, `lcd_ctrl`) | `ram := fibonacci_ram` | Integração ponta a ponta com `CLK_DIV_HALF_TICKS => 2` e `LCD_SIM_MODE => true`: captura nos pinos reais do LCD até `"HALT"` e `"MEM[255] 233"`, e verificação dos LEDs finais `led(6 downto 1) = "001001"` | `FULL SYSTEM (MAIN + FIBONACCI) TEST PASSED SUCCESSFULLY.` |

**Observação operacional de simulação:** como `RAM.vhd` seleciona `final_ram` por padrão, ao executar `tb_cpu.vhd` deve-se atribuir `signal ram : RAM_t := isa_ram;`, e ao executar `tb_main.vhd`, deve-se atribuir `signal ram : RAM_t := fibonacci_ram;`.

---

## 9. Conclusão

A implementação do processador de 8 bits na FPGA Xilinx Spartan-3E cumpriu integralmente as especificações arquiteturais e funcionais propostas. A separação clara entre datapath, ALU combinacional de 9 bits, memória RAM síncrona na borda de descida e Unidade de Controle de 4 estados na borda de subida eliminou estados de espera desnecessários e garantiu temporização uniforme para todas as 32 instruções da ISA.

O encapsulamento do controlador do LCD em $50\text{ MHz}$ com sincronização entre domínios de clock e conversão BCD integrada, aliado à parametrização do divisor de clock e à preservação da interface de `RAM_8x256`, resultou em um sistema modular, validado tanto nos quatro *testbenches* auto-verificáveis no ISim quanto nos testes com os programas `fibonacci_ram`, `isa_ram` e `final_ram`, e pronto para o carregamento direto de novos programas na apresentação final.

#### Obs: os registro fotográficos e vídeo de demonstração não foram colocados aqui, assim como as fórmulas de onda, porque a apresentação realizada na sala de aula já mostrou-as ao professor (e foram validadas).