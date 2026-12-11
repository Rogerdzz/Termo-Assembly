# TERMO em Assembly — Processador ICMC

Jogo de adivinhar palavras de 5 letras, no estilo do [Termo](https://term.ooo), escrito em Assembly para o **Processador ICMC**. Trabalho da disciplina **SSC0513 – Organização e Arquitetura de Computadores** (ICMC‑USP, Prof. Eduardo do Valle Simões).

![Telas do jogo](imagens/telas_termo.png)

## Integrantes

| Nome | Nº USP |
|------|--------|
| _preencher_ | _preencher_ |
| _preencher_ | _preencher_ |
| _preencher_ | _preencher_ |

## Vídeo de apresentação

**Link:** _inserir aqui o link do YouTube ou do Google Drive_

## O que está neste repositório

| Arquivo | Conteúdo |
|---------|----------|
| `termo.asm` | O jogo (código comentado + listas de palavras no final) |
| `simple_simulator.c` | Simple Simulator completo: o Processador ICMC implementado em C |
| `ferramentas/gera_listas.py` | Script que gerou as listas de palavras do jogo |
| `imagens/` | Capturas de tela |

O `charmap.mif` **não foi alterado**: o jogo usa o mapa de caracteres padrão da disciplina.

## Como jogar

- O jogo sorteia uma palavra secreta de 5 letras. Você tem **6 tentativas**.
- Digite uma palavra (sem acentos) e aperte **ENTER**. Só são aceitas palavras do dicionário do jogo.
- Cada letra ganha uma cor:
  - **verde**: a letra está na palavra, no lugar certo;
  - **amarela**: a letra está na palavra, mas em outro lugar;
  - **cinza**: a letra não está na palavra.
- O teclado na tela mostra a melhor informação que você já tem de cada letra.
- **BACKSPACE**, **DELETE** ou **`-`** apagam a última letra. A tecla `-` existe porque o simulador do pacote Windows não repassa o BACKSPACE para o programa.
- No fim da partida: **S** (ou ENTER) joga de novo e **N** sai.

## Como rodar

### No simulador da disciplina (pacote Windows "Tudo Pronto Fácil")

1. Copie `termo.asm` para a pasta `..\Simulador\` (a mesma do `Hello4.asm` e do `charmap.mif`).
2. Abra o `termo.asm` no Sublime que vem no pacote.
3. Aperte **F7**: o montador gera `termo.mif` e o simulador abre.
4. O simulador abre parado: aperte **Home** para rodar (Home de novo pausa, **End** executa uma instrução por vez e **Insert** reinicia). Depois jogue pelo teclado.

### No Linux (montador + simulador do repositório Processador-ICMC)

```sh
montador termo.asm          # gera termo.mif
sim termo.mif charmap.mif
```

### No Simple Simulator deste repositório (terminal)

```sh
gcc simple_simulator.c -O3 -o simple_simulator -lm
./simple_simulator termo.mif
```

No Windows, o mesmo código compila com MinGW (`gcc simple_simulator.c -O3 -o simple_simulator.exe -lm`) e deve ser rodado no Terminal do Windows 10/11, que entende as cores ANSI. Ctrl+C encerra o simulador; depois do `HALT`, `r` reinicia e `q` sai.

![Termo rodando no Simple Simulator](imagens/simple_simulator_terminal.png)

## Como o jogo funciona

### Ideia geral

A tela do processador tem 40 × 30 caracteres. A posição de um caractere é `40 × linha + coluna`, e a palavra enviada com `OUTCHAR` tem o código ASCII nos bits 7–0 e a cor nos bits 15–8. Exemplo: o `[` da primeira casa do tabuleiro fica na linha 4, coluna 10, ou seja, na posição `40·4 + 10 = 170`.

Fluxo do programa:

```
main → TelaInicial (regras; espera ENTER e gera a semente)
NovoJogo:
    SorteiaPalavra → IniciaJogo
    repete até 6 vezes:
        MarcaLinhaAtual → LeTentativa → AvaliaTentativa → PintaTentativa
        se 5 letras verdes → Venceu
    Perdeu (mostra a palavra)
FimDeJogo: placar → "Jogar de novo? (S/N)"
```

### Mapa da memória

| Endereços | Conteúdo |
|-----------|----------|
| 0–1 | `jmp main` |
| 2–54 | Variáveis globais (`Segredo`, `Tentativa`, `Resultado`, `Usado`, `EstadoTecla`, ...) |
| 55–59 | Tabela de cores |
| 60–658 | Mensagens (`string`) |
| 659–1797 | Código |
| 1798–1799 | `NRespostas`, `NDicionario` |
| 1800–4799 | `Respostas`: 500 palavras que podem ser sorteadas |
| 4800–24395 | `Dicionario`: 3266 palavras aceitas como tentativa |
| fim da memória | Pilha (o simulador põe o SP perto do endereço 32767 e ela cresce para baixo) |

Cada palavra ocupa **6 posições** (5 letras + `\0`). Por isso a palavra de índice *i* começa em `Respostas + 6·i`. Exemplo: a palavra de índice 3 começa em `1800 + 18 = 1818`. Tudo cabe em 32K palavras, então o jogo também roda nos simuladores e FPGAs de 32K.

### Sub-rotinas

| Rotina | O que faz |
|--------|-----------|
| `TelaInicial` | Desenha as regras com a legenda de cores e espera ENTER |
| `SorteiaPalavra` | Copia `Respostas[Semente mod NRespostas]` para `Segredo` |
| `IniciaJogo` | Zera o estado e desenha o tabuleiro, o teclado e o placar |
| `LeTentativa` | Editor da linha: letras, apagar, ENTER; valida no dicionário |
| `BuscaDicionario` | Busca linear da tentativa na lista `Dicionario` |
| `AvaliaTentativa` | Calcula verde / amarelo / cinza (ver abaixo) |
| `PintaTentativa` | Revela as cores casa por casa e atualiza o teclado |
| `ContaVerdes` | Conta quantas letras ficaram verdes |
| `DesenhaCelula` | Desenha `[c]` na casa (linha, coluna) |
| `DesenhaTeclado` / `ImprimeTeclas` | Teclado QWERTY colorido pelo estado de cada letra |
| `MostraMensagem` | Escreve um aviso centralizado na linha 16 |
| `ImprimeNumero` | Escreve um número com 3 dígitos usando `DIV` e `MOD` por 10 |
| `ImprimeStr`, `ApagaTela` | Rotinas dos exemplos da disciplina (`Hello4.asm`, `Forca.asm`) |
| `digLetra` | Espera uma tecla e espera soltar (item 17 das "Dicas de Jogos") |
| `Delay` | Pausa para o efeito de revelar as letras |

### Avaliação das letras (`AvaliaTentativa`)

São duas passadas sobre as 5 letras:

1. **Verdes:** se `Tentativa[i] == Segredo[i]`, a letra fica verde e a posição *i* do segredo é marcada como usada.
2. **Amarelas:** para cada letra que não ficou verde, procura a mesma letra numa posição **ainda não usada** do segredo. Se achar, a letra fica amarela e aquela posição passa a ser usada. Se não achar, fica cinza.

O vetor `Usado` é o que trata as letras repetidas. Exemplo com segredo `GASTO` e tentativa `SALSA`:

| Letra | S | A | L | S | A |
|-------|---|---|---|---|---|
| Resultado | amarela | **verde** | cinza | cinza | cinza |

O `A` da posição 1 é verde e gasta o único `A` do segredo, então o último `A` fica cinza. O primeiro `S` gasta o único `S`, então o segundo `S` também fica cinza.

### Sorteio da palavra

O processador não tem gerador de números aleatórios. Por isso a rotina `digLetra` soma 1 na variável `Semente` a cada vez que lê o teclado sem tecla apertada. Como cada pessoa demora um tempo diferente para apertar ENTER, o valor de `Semente` fica imprevisível, e a palavra sorteada é `Respostas[Semente mod 500]`.

### Cores

As ferramentas da disciplina usam duas paletas: a de **16 cores** (simulador do pacote, goICMCsim), que lê os bits 11–8, e a de **256 cores** (ICMC IDE, FPGA RGB8), que lê os bits 15–8 como `NOT(RRRGGGBB)`. O jogo usa valores que funcionam nas duas:

| Cor | Valor | 16 cores | 256 cores |
|-----|-------|----------|-----------|
| verde | 57856 (`0xE200`) | verde | verde |
| amarela | 2816 (`0x0B00`) | amarelo | âmbar |
| cinza | 18432 (`0x4800`) | cinza | lilás acinzentado |
| destaque | 6400 (`0x1900`) | vermelho | rosa |

Para trocar as cores, basta editar a tabela `TabelaCor` no início do `termo.asm`.

## Simple Simulator (`simple_simulator.c`)

O arquivo parte do `simple_simulator_template.c` do repositório [Processador-ICMC](https://github.com/simoesusp/Processador-ICMC) e completa o processador. Cada instrução é feita apenas com os sinais de controle do caminho de dados (seleção dos multiplexadores `selM1`…`selM6`, `LoadXX`, `IncXX`, `DecSP` e `RW`), seguindo o diagrama do processador.

| Instrução | Ciclos (depois do FETCH) |
|-----------|--------------------------|
| `LOADN` | DECODE: `Rx ← M[PC]`, `PC++` |
| `LOAD` | DECODE: `MAR ← M[PC]`, `PC++` · EXECUTE: `Rx ← M[MAR]` |
| `STORE` | DECODE: `MAR ← M[PC]`, `PC++` · EXECUTE: `M[MAR] ← Rx` |
| `LOADI` | DECODE: `Rx ← M[Ry]` (endereço via Mux4 → Mux1) |
| `STOREI` | DECODE: `M[Rx] ← Ry` (dado via Mux3 → Mux5) |
| `MOV` | DECODE: `Rx ← Ry`, `Rx ← SP` ou `SP ← Rx` (bits 1–0 do IR) |
| `ADD` … `NOT` | DECODE: `Rx ← ULA(Ry, Rz)`, `FR ← flags` |
| `INC` / `DEC` | DECODE: `Rx ← ULA(Rx, 1)` (Mux4 = 8 coloca a constante 1) |
| `CMP` | DECODE: `FR ← compara(Rx, Ry)` |
| `JMP` / `Jcond` | DECODE: `PC ← M[PC]` se a condição vale, senão `PC++` |
| `CALL` / `Ccond` | DECODE: `M[SP] ← PC`, `SP--` · EXECUTE: `PC ← M[PC]` |
| `RTS` | DECODE: `SP++` · EXECUTE: `PC ← M[SP]` · EXECUTE2: `PC++` |
| `PUSH` | DECODE: `M[SP] ← Rx` (ou `FR`), `SP--` |
| `POP` | DECODE: `SP++` · EXECUTE: `Rx ← M[SP]` (ou `FR`) |

Além disso:

- o teclado foi ligado ao Mux2 (`selM2 = sTECLADO`, que estava como TODO no template);
- a ULA trabalha com 16 bits: o `ADD` gera carry e descarta o bit 17, e o `SUB` liga a flag de negativo e guarda o resultado em complemento de 2;
- o `OUTCHAR` desenha numa tela de 40 × 30 no terminal, com as 16 cores do processador;
- o `INCHAR` lê o teclado sem travar e devolve 255 quando nenhuma tecla foi apertada;
- o nome do `.mif` pode ser passado na linha de comando (sem argumento, lê `cpuram.mif`).

Teste rápido: o programa `TesteCPU.asm` do professor deve escrever `A B C D E F G H I J K L M N O P` na primeira linha.

## Listas de palavras

As palavras estão sem acentos (como no Termo, `AVIÃO` vira `AVIAO`) e foram geradas pelo script `ferramentas/gera_listas.py`:

- **Dicionário (3266 palavras):** palavras de 5 letras da lista de frequência do português do [FrequencyWords](https://github.com/hermitdave/FrequencyWords) que o corretor ortográfico pt_BR do [LibreOffice](https://github.com/LibreOffice/dictionaries) aceita.
- **Respostas (500 palavras):** as mais frequentes entre as que são verbetes do dicionário, tirando plurais, nomes próprios, estrangeirismos, palavrões e palavras gramaticais.

Para gerar de novo: `python3 ferramentas/gera_listas.py termo.asm <pt_br_50k.txt> <caminho/pt_BR>`. O script substitui as listas no final do `termo.asm`.

## Testes realizados

- Montagem com o montador atual (`Montador_Ultimo_Beta_64Kb`) e com o montador antigo do pacote Linux: os dois geram o mesmo código.
- Partidas completas (vitória, derrota, palavra inválida, palavra incompleta, apagar letras, jogar de novo, sair) no Simple Simulator deste repositório e numa versão sem interface do simulador de referência do repositório Processador-ICMC.
- A rotina `AvaliaTentativa` foi comparada com uma implementação de referência em 230 pares de palavras, a maioria com letras repetidas: todos os resultados foram iguais.

## Referências

- Processador ICMC (manual, montador, simuladores e exemplos): <https://github.com/simoesusp/Processador-ICMC>
- Página da disciplina: <https://gitlab.com/simoesusp/disciplinas/-/tree/master/SSC0513-BSI_Organizacao-e-Arquitetura-de-Computadores>
- goICMCsim: <https://github.com/lucasgpulcinelli/goICMCsim>
- ICMC IDE: <https://github.com/ICMC-IDE/icmc-ide>
