; ######################################################################
; ##                                                                  ##
; ##   TERMO  -  jogo de adivinhar palavras de 5 letras               ##
; ##                                                                  ##
; ######################################################################
;
; ======================================================================
;   1. REGRAS DO JOGO
; ======================================================================
;   -O programa sorteia uma palavra secreta de 5 letras
;   -O jogador tem 6 tentativas. Cada tentativa precisa ser uma palavra
;     de 5 letras que exista no dicionario do jogo.
;   -Depois de cada tentativa, cada letra ganha uma cor:
;       VERDE    -> a letra existe na palavra e esta no lugar certo
;       AMARELA  -> a letra existe na palavra, mas em outro lugar
;       CINZA    -> a letra nao existe na palavra ou já foi usada
;   -Acertou as 5 letras -> vitoria. Errou 6 vezes -> derrota.
;
; ======================================================================
;   2. COMO JOGAR 
; ======================================================================
;
;   Teclas do jogo:
;     letras A..Z (ou a..z)            -> escrevem na linha atual
;     ENTER (codigo 13)                -> confirma a palavra
;     BACKSPACE (8), DELETE (127), '-' -> apagam a ultima letra
;       (o '-' existe porque o simulador do pacote Windows nao repassa
;        o BACKSPACE para o programa)
;     S / N (no fim da partida)        -> joga de novo / sai
;
; ======================================================================
;   3. LEMBRETE DO PROCESSADOR ICMC
; ======================================================================
;   - 8 registradores de 16 bits: r0 .. r7
;   - Memoria de 32K palavras de 16 bits
;   - Pilha comeca no fim da memoria e cresce para baixo
;   - FR: guarda o resultado da ultima comparacao/conta
;
;   Instrucoes usadas (Rx, Ry, Rz = registradores; END = endereco):
;     loadn  Rx, #N      Rx <- N              (N é um NUMERO imediato)
;     load   Rx, END     Rx <- M[END]         (le uma variavel)
;     store  END, Rx     M[END] <- Rx         (escreve numa variavel)
;     loadi  Rx, Ry      Rx <- M[Ry]          (le o endereco que esta' em Ry)
;     storei Rx, Ry      M[Rx] <- Ry          (escreve no endereco que esta' em Rx)
;     mov    Rx, Ry      Rx <- Ry
;     add / sub / mul / div / mod  Rx, Ry, Rz     Rx <- Ry (op) Rz
;     inc Rx / dec Rx    Rx <- Rx + 1 / Rx <- Rx - 1
;     cmp Rx, Ry         compara e liga UMA flag: igual, maior ou menor
;     jmp END            pula sempre
;     jeq / jne          pula se igual / se diferente     (depois de cmp)
;     jgr / jle          pula se MAIOR / se MENOR (estrito!) (depois de cmp)
;     jz  / jnz          pula se o resultado deu zero / nao deu zero
;                        (depois de inc, dec, add, sub ...)
;     call END / rts     chama sub-rotina / volta dela (usa a pilha)
;     push Rx / pop Rx   guarda / recupera um registrador na pilha
;     inchar Rx          Rx <- tecla apertada (255 = nenhuma tecla)
;     outchar Rx, Ry     tela[Ry] <- Rx   (Rx = caractere + cor)
;     halt               para o processador
;
;   Diretivas do montador:
;     Nome : var #N              reserva N palavras de memoria
;     static Nome + #i, #V       coloca o valor V na posicao Nome+i
;     Nome : string "TEXTO"      grava os codigos ASCII + um 0 no final
;     #'A'                       numero do caractere 'A' (65)
;
; ======================================================================
;   4. TELA E CORES
; ======================================================================
;   A tela tem 40 colunas x 30 linhas = 1200 posicoes:
;        posicao = 40 * linha + coluna       (ex.: linha 4, col 10 -> 170)
;   O outchar recebe UMA palavra de 16 bits com:
;        bits  7..0  -> codigo ASCII do caractere
;        bits 15..8  -> cor
;   Por isso, para escrever 'A' verde basta SOMAR: 'A' + cor_verde.
;
;   Como a tela do jogo fica
;
;      coluna ->     0         1         2         3
;                    0123456789012345678901234567890123456789
;   lin  0 (pos    0) |                                        |
;   lin  1 (pos   40) |               T E R M O                | titulo
;   lin  2 (pos   80) |                                        |
;   lin  3 (pos  120) |                                        |
;   lin  4 (pos  160) |          [S] [A] [L] [S] [A]           | tentativa 0 (casa [0,0] em 170)
;   lin  5 (pos  200) |                                        |
;   lin  6 (pos  240) |        > [B] [L] [U] [S] [A]           | tentativa 1
;   lin  7 (pos  280) |                                        |
;   lin  8 (pos  320) |          [ ] [ ] [ ] [ ] [ ]           | tentativa 2
;   lin  9 (pos  360) |                                        |
;   lin 10 (pos  400) |          [ ] [ ] [ ] [ ] [ ]           | tentativa 3
;   lin 11 (pos  440) |                                        |
;   lin 12 (pos  480) |          [ ] [ ] [ ] [ ] [ ]           | tentativa 4
;   lin 13 (pos  520) |                                        |
;   lin 14 (pos  560) |          [ ] [ ] [ ] [ ] [ ]           | tentativa 5
;   lin 15 (pos  600) |                                        |
;   lin 16 (pos  640) |              MAGNIFICO!                | mensagens (640..679)
;   lin 17 (pos  680) |                                        |
;   lin 18 (pos  720) |          Q W E R T Y U I O P           | teclado (730)
;   lin 19 (pos  760) |                                        |
;   lin 20 (pos  800) |           A S D F G H J K L            | teclado (811)
;   lin 21 (pos  840) |                                        |
;   lin 22 (pos  880) |             Z X C V B N M              | teclado (893)
;   lin 23 (pos  920) |                                        |
;   lin 24 (pos  960) |  ENTER confirma | BACKSPACE ou - apaga | ajuda (962)
;   lin 25 (pos 1000) |                                        |
;   lin 26 (pos 1040) |          Jogar de novo? (S/N)          | pergunta (1050)
;   lin 27 (pos 1080) |                                        |
;   lin 28 (pos 1120) |       Jogos: 001   Vitorias: 001       | placar (1127)
;   lin 29 (pos 1160) |                                        |
;   (a seta ">" fica na coluna 8; cada casa "[X]" ocupa 4 colunas)
;
; ======================================================================
;   5. MAPA DA MEMORIA (enderecos gerados pelo montador)
; ======================================================================
;
;        endereco            conteudo
;      +---------------+----------------------------------------------+
;      |     0 -     1 | jmp main (instrucao + endereco do main)      |
;      +---------------+----------------------------------------------+
;      |     2 -     7 | Segredo      (6)                             |
;      +---------------+----------------------------------------------+
;      |     8 -    13 | Tentativa    (6)                             |
;      +---------------+----------------------------------------------+
;      |    14 -    18 | Resultado    (5)                             |
;      +---------------+----------------------------------------------+
;      |    19 -    23 | Usado        (5)                             |
;      +---------------+----------------------------------------------+
;      |    24 -    49 | EstadoTecla  (26, uma por letra)             |
;      +---------------+----------------------------------------------+
;      |    50 -    54 | Letra, LinhaAtual, Semente, Jogos, Vitorias  |
;      +---------------+----------------------------------------------+
;      |    55 -    59 | TabelaCor (4) e CorDestaque (1)              |
;      +---------------+----------------------------------------------+
;      |    60 -   658 | mensagens (string)                           |
;      +---------------+----------------------------------------------+
;      |   659 -  1797 | CODIGO (main e sub-rotinas)                  |
;      +---------------+----------------------------------------------+
;      |  1798 -  1799 | NRespostas = 500, NDicionario = 3266         |
;      +---------------+----------------------------------------------+
;      |  1800 -  4799 | Respostas: 500 palavras x 6                  |
;      +---------------+----------------------------------------------+
;      |  4800 - 24395 | Dicionario: 3266 palavras x 6                |
;      +---------------+----------------------------------------------+
;      | 24396 - ...   | livre (entre o dicionario e a pilha)         |
;      +---------------+----------------------------------------------+
;      |  ... - 32767  | PILHA: comeca perto de 32767 e cresce para   |
;      |               | baixo (cada push/call desce o SP)            |
;      +---------------+----------------------------------------------+
;   Total ocupado: 24396 palavras -> cabe nas 32K (32768) da memoria.
;
; ======================================================================
;   6. CONVENCOES DE REGISTRADORES
; ======================================================================
;   - Os parametros das sub-rotinas vao em registradores, sempre os
;     mesmos para o mesmo papel:
;         r0 = posicao na tela
;         r1 = endereco de uma string
;         r2 = cor
;         r3 = cor
;   - Toda sub-rotina faz "push" dos registradores que vai estragar e
;     "pop" deles antes do "rts". Assim quem chamou
;     nao perde nada. A excecao e' quando o registrador e' a RESPOSTA da
;     sub-rotina.
;
; ======================================================================
;   7. ESTRUTURA DO PROGRAMA
; ======================================================================
;
;          main
;            |
;      TelaInicial ............ regras + espera ENTER (gera a semente)
;            |
;   +--> NovoJogo
;   |        |
;   |   SorteiaPalavra ........ Segredo <- Respostas[Semente mod 500]
;   |   IniciaJogo ............ zera o estado e desenha a tela
;   |        |
;   |   +-> LoopTentativas (ate 6 vezes)
;   |   |      MarcaLinhaAtual ... seta '>' na linha da vez
;   |   |      LeTentativa ....... le 5 letras + ENTER (palavra valida)
;   |   |      AvaliaTentativa ... calcula verde / amarelo / cinza
;   |   |      PintaTentativa .... pinta a linha e o teclado
;   |   |      ContaVerdes = 5? --- sim --> Venceu --+
;   |   |           | nao                            |
;   |   +-- LinhaAtual < 6?                          |
;   |               | nao (acabaram as tentativas)   |
;   |           Perdeu (mostra a palavra)            |
;   |               |                                |
;   |           FimDeJogo <--------------------------+
;   |               |  placar + "Jogar de novo? (S/N)"
;   +------- 'S' ---+
;                   'N' --> Sair --> HALT
;
; ######################################################################


jmp main                        ; A memoria comeca com o programa na posicao 0:
                                ; o processador comeca executando o endereco 0.
                                ; Como logo abaixo vem a area de dados,
                                ; esta primeira instrucao
                                ; pula por cima deles e vai direto para o main.
                                ; Sem ela, o processador tentaria "executar" as
                                ; variaveis como se fossem instrucoes.


; ======================================================================
;   VARIAVEIS GLOBAIS
;   Ficam logo depois do "jmp main" e podem ser usadas por todas as
;   sub-rotinas. "var #N" reserva N palavras
; ======================================================================
Segredo     : var #6    ; palavra secreta sorteada: 5 letras + '\0' no fim.
                        ;   ex.: "GASTO" -> 'G','A','S','T','O',0
Tentativa   : var #6    ; palavra que o jogador esta' digitando (5 letras + '\0')
Resultado   : var #5    ; resultado de cada uma das 5 letras da tentativa:
                        ;   1 = cinza, 2 = amarela, 3 = verde
                        ;   (o 0 fica para "ainda nao avaliada")
Usado       : var #5    ; Usado[j] = 1 quando a letra j do Segredo ja' foi
                        ;   "gasta" para pintar alguma letra da tentativa.
                        ;   E' o que faz letras repetidas funcionarem certo.
EstadoTecla : var #26   ; uma posicao por letra do alfabeto (A=0 ... Z=25):
                        ;   guarda a MELHOR cor ja' vista daquela letra, para
                        ;   pintar o teclado da tela (0 = nunca usada).
Letra       : var #1    ; ultima tecla lida pela sub-rotina digLetra
LinhaAtual  : var #1    ; numero da tentativa atual: 0 (primeira) .. 5 (sexta)
Semente     : var #1    ; contador que nao para de subir enquanto o jogo espera
                        ;   uma tecla; usado para sortear a palavra
Jogos       : var #1    ; quantas partidas ja' foram jogadas (placar)
Vitorias    : var #1    ; quantas partidas foram vencidas (placar)


; ======================================================================
;   TABELA DE CORES
;   e um vetor: TabelaCor[resultado] = cor. Assim, para pintar uma letra
;   com o resultado r basta ler o endereco (TabelaCor + r).
;
;   o valor da cor vai nos bits 15..8 da palavra do outchar. As
;   ferramentas da disciplina usam duas paletas diferentes:
;     - paleta de 16 cores:
;           so olha os bits 11..8 (numero da cor de 0 a 15)
;     - paleta de 256 cores (ICMC IDE, FPGA RGB8):
;           olha os bits 15..8 como NOT(RRRGGGBB)
;   Os valores abaixo foram escolhidos para dar a cor certa NAS DUAS.
;   ex.: 57856 = 0xE200 -> bits 11..8 = 0x2 = verde na paleta de 16;
;        bits 15..8 = 0xE2, NOT(0xE2) = 0x1D = 000 111 01 = R0 G7 B1
;        = verde na paleta de 256.
; ======================================================================
TabelaCor : var #4
static TabelaCor + #0, #0       ; TabelaCor[0] = 0     = branco  (ainda nao avaliada)
static TabelaCor + #1, #18432   ; TabelaCor[1] = 0x4800 = cinza  (nao esta na palavra)
static TabelaCor + #2, #2816    ; TabelaCor[2] = 0x0B00 = amarelo (outro lugar)
static TabelaCor + #3, #57856   ; TabelaCor[3] = 0xE200 = verde  (lugar certo)

CorDestaque : var #1            ; cor dos avisos e da seta '>'
static CorDestaque + #0, #6400  ; 0x1900 = vermelho (16 cores) / rosa (256 cores)


; ======================================================================
;   MENSAGENS
;   "string" grava cada caractere numa palavra da memoria e coloca um 0
;   no final. Esse 0 ('\0') e' como as rotinas sabem onde o texto acaba.
;   ex.: StrJogos ocupa 7 palavras: 'J','o','g','o','s',':',0
;   (O charmap da disciplina so' tem ASCII: por isso nao ha acentos.)
; ======================================================================
StrTitulo      : string "T E R M O"                          ; titulo (linha 1)
StrInstr0      : string "COMO JOGAR"                         ; tela inicial ...
StrInstr1      : string "Descubra a palavra secreta de"
StrInstr2      : string "5 letras em ate 6 tentativas."
StrInstr3      : string "A cor de cada letra mostra o quao"
StrInstr4      : string "perto voce esta:"
StrInstrVerde  : string "certa, no lugar certo"              ; legenda verde
StrInstrAmar   : string "existe, mas em outro lugar"         ; legenda amarela
StrInstrCinza  : string "nao existe na palavra"              ; legenda cinza
StrInstr5      : string "Digite sem acentos (ex.: AVIAO)."
StrInstr6      : string "Pressione ENTER para comecar"
StrAjuda       : string "ENTER confirma | BACKSPACE ou - apaga"  ; linha 24
StrJogos       : string "Jogos:"                             ; placar (linha 28)
StrVitorias    : string "Vitorias:"
StrFaltam      : string "Digite as 5 letras!"                ; aviso: ENTER com < 5
StrNaoAceita   : string "Palavra nao aceita"                 ; aviso: fora do dicionario
StrPerdeu      : string "A palavra era:"                     ; fim: derrota
StrDeNovo      : string "Jogar de novo? (S/N)"               ; fim de partida
StrTchau       : string "Obrigado por jogar TERMO!"          ; ao sair

; Teclado da tela (layout QWERTY). Os espacos so' separam as letras:
; a rotina ImprimeTeclas pula os espacos e pinta cada letra com a cor
; guardada em EstadoTecla.
StrTeclado1    : string "Q W E R T Y U I O P"
StrTeclado2    : string "A S D F G H J K L"
StrTeclado3    : string "Z X C V B N M"

; mensagens de vitoria, uma para cada tentativa (1a, 2a, ... 6a).
; todas tem exatamente 20 caracteres (completadas com espacos, ja
; centralizadas). Como cada uma ocupa 20 + 1 ('\0') = 21 palavras e elas
; estao uma atras da outra na memoria, elas formam um VETOR DE STRINGS:
;     endereco da mensagem k = MsgVitoria + 21 * k
; ex.: acertou na 2a tentativa (LinhaAtual = 1) -> MsgVitoria + 21
;      = endereco de "    MAGNIFICO!      ".
; Os rotulos MsgVitoria1..5 nao sao usados pelo codigo: so' deixam
; claro onde cada mensagem comeca.
MsgVitoria     : string "      GENIAL!       "    ; acertou na 1a
MsgVitoria1    : string "    MAGNIFICO!      "    ; acertou na 2a
MsgVitoria2    : string "  IMPRESSIONANTE!   "    ; acertou na 3a
MsgVitoria3    : string "    EXCELENTE!      "    ; acertou na 4a
MsgVitoria4    : string "    MUITO BEM!      "    ; acertou na 5a
MsgVitoria5    : string "  UFA! POR POUCO!   "    ; acertou na 6a


; ######################################################################
; ##                     PROGRAMA PRINCIPAL                           ##
; ######################################################################
;   Pseudocodigo:
;       Jogos = Vitorias = Semente = 0
;       TelaInicial()
;       repetir:                                  (NovoJogo)
;           SorteiaPalavra(); IniciaJogo()
;           para LinhaAtual = 0 .. 5:             (LoopTentativas)
;               le, avalia e pinta a tentativa
;               se 5 verdes: Vitorias++, mensagem, vai para FimDeJogo
;           mostra "A palavra era: XXXXX"         (perdeu)
;           FimDeJogo: Jogos++, placar, pergunta S/N
;       ate' o jogador apertar N
; ======================================================================
main:
	loadn r0, #0            ; r0 <- 0 (loadn = carrega um numero fixo)
	store Jogos, r0         ; Jogos    <- 0  (store = grava r0 na variavel)
	store Vitorias, r0      ; Vitorias <- 0
	store Semente, r0       ; Semente  <- 0  (vai crescer enquanto o jogo
	                        ;                  espera o ENTER da tela inicial)

	call TelaInicial        ; mostra as regras e espera o enter
	                        ; "call" guarda na pilha o endereco de volta e
	                        ; pula para a sub-rotina; o "rts" dela volta para
	                        ; a linha de baixo.

NovoJogo:                   ; <- ponto de partida de CADA partida
	call SorteiaPalavra     ; Segredo <- uma palavra de Respostas (sorteada)
	call IniciaJogo         ; LinhaAtual = 0, teclado zerado, tela desenhada

LoopTentativas:             ; <- repete uma vez para cada tentativa
	call MarcaLinhaAtual    ; desenha a seta '>' na frente da linha da vez
	call LeTentativa        ; o jogador digita; so volta com uma palavra
	                        ;   de 5 letras que esta no dicionario
	call AvaliaTentativa    ; compara Tentativa com Segredo -> Resultado[]
	call PintaTentativa     ; pinta as 5 casas e atualiza o teclado da tela

	call ContaVerdes        ; r0 <- quantas letras ficaram verdes
	loadn r1, #5            ; r1 <- 5
	cmp r0, r1              ; compara: 5 verdes?
	jeq Venceu              ;   sim -> acertou a palavra!

	load r0, LinhaAtual     ; nao acertou: passa para a proxima tentativa
	inc r0                  ;   LinhaAtual = LinhaAtual + 1
	store LinhaAtual, r0    ; LinhaAtual <- r0
	loadn r1, #6            ; ja' foram as 6 tentativas?
	cmp r0, r1              ; compara r0 com r1
	jne LoopTentativas      ;   ainda nao (0..5) -> mais uma tentativa
	                        ;   sim -> cai no codigo de derrota abaixo

; ---- Perdeu: escreve "A palavra era: XXXXX" na linha 16 ----
	loadn r0, #650          ; r0 = posicao: linha 16, coluna 10 (40*16+10)
	loadn r1, #StrPerdeu    ; r1 = ENDERECO do texto (o '#' pega o endereco)
	load r2, CorDestaque    ; r2 = cor do texto (vermelho)
	call ImprimeStr         ; escreve "A palavra era:" (14 caracteres)
	loadn r0, #665          ; logo depois: coluna 25 (10 + 14 + 1 espaco)
	loadn r1, #Segredo      ; r1 = endereco da palavra secreta
	loadn r2, #3            ; r2 = 3 (resultado "verde") ...
	call CorDoResultado     ;   ... que vira a COR verde: r2 <- TabelaCor[3]
	call ImprimeStr         ; escreve a palavra secreta em verde
	jmp FimDeJogo           ; pula o trecho de vitoria

; ---- Venceu: escolhe a mensagem conforme a tentativa em que acertou ----
Venceu:
	load r0, Vitorias       ; Vitorias = Vitorias + 1
	inc r0                  ; r0 = r0 + 1
	store Vitorias, r0      ; Vitorias <- r0
	load r0, LinhaAtual     ; r0 = k = tentativa do acerto (0..5)
	loadn r1, #21           ; cada mensagem ocupa 21 palavras
	mul r0, r0, r1          ; r0 = 21 * k
	loadn r1, #MsgVitoria   ; r1 = endereco da 1a mensagem
	add r1, r1, r0          ; r1 = MsgVitoria + 21*k  (mensagem k do vetor)
	loadn r0, #650          ; posicao: linha 16, coluna 10
	loadn r2, #3            ; cor verde (resultado 3 -> TabelaCor[3])
	call CorDoResultado     ; chama CorDoResultado: r2 <- TabelaCor[r2] (resultado vira cor)
	call ImprimeStr         ; ex.: k = 1 -> "    MAGNIFICO!      "

; ---- Fim de partida (vitoria ou derrota) ----
FimDeJogo:
	load r0, Jogos          ; Jogos = Jogos + 1
	inc r0                  ; r0 = r0 + 1
	store Jogos, r0         ; Jogos <- r0
	call DesenhaPlacar      ; reescreve "Jogos: 00X   Vitorias: 00Y"

	loadn r0, #1050         ; linha 26, coluna 10
	loadn r1, #StrDeNovo    ; "Jogar de novo? (S/N)"
	loadn r2, #0            ; cor 0 = branco
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2

FimDeJogo_Espera:           ; espera S, s, ENTER, N ou n
	call digLetra           ; Letra <- tecla. Enquanto espera, a Semente
	                        ;   continua subindo: a proxima partida sorteia
	                        ;   outra palavra.
	load r0, Letra          ; r0 <- Letra
	loadn r1, #'S'          ; 'S' maiusculo?
	cmp r0, r1              ; compara r0 com r1
	jeq NovoJogo            ;   -> nova partida
	loadn r1, #'s'          ; 's' minusculo?
	cmp r0, r1              ; compara r0 com r1
	jeq NovoJogo            ; se igual, vai para NovoJogo
	loadn r1, #13           ; ENTER (13) tambem comeca outra partida
	cmp r0, r1              ; compara r0 com r1
	jeq NovoJogo            ; se igual, vai para NovoJogo
	loadn r1, #'N'          ; 'N' maiusculo?
	cmp r0, r1              ; compara r0 com r1
	jeq Sair                ;   -> encerra
	loadn r1, #'n'          ; 'n' minusculo?
	cmp r0, r1              ; compara r0 com r1
	jeq Sair                ; se igual, vai para Sair
	jmp FimDeJogo_Espera    ; qualquer outra tecla: continua esperando

Sair:
	call ApagaTela          ; limpa a tela inteira
	loadn r0, #567          ; linha 14, coluna 7 (40*14+7)
	loadn r1, #StrTchau     ; "Obrigado por jogar TERMO!"
	loadn r2, #3            ; em verde
	call CorDoResultado     ; chama CorDoResultado: r2 <- TabelaCor[r2] (resultado vira cor)
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	halt                    ; para o processador


; ######################################################################
; ##                        TELA INICIAL                              ##
; ######################################################################
;   O que faz: limpa a tela, desenha o titulo, as regras e uma legenda
;              com uma "pecinha" de cada cor; depois espera o ENTER.
;   Entrada:   nada.      Saida: nada (mas a Semente muda enquanto espera).
;   Todas as posicoes = 40*linha + coluna. ex.: 283 = 40*7 + 3.
; ======================================================================
TelaInicial:
	push r0                 ; guarda r0..r3 na pilha: esta rotina vai usa-los
	push r1                 ;   e quem chamou nao pode perder o que havia neles
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha

	call ApagaTela          ; tela toda com espacos
	call DesenhaTitulo      ; "T E R M O" colorido na linha 1

	loadn r2, #0            ; r2 = cor 0 (branco) para os proximos textos
	loadn r0, #175          ; linha 4, coluna 15
	loadn r1, #StrInstr0    ; "COMO JOGAR"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #283          ; linha 7, coluna 3
	loadn r1, #StrInstr1    ; "Descubra a palavra secreta de"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #323          ; linha 8, coluna 3
	loadn r1, #StrInstr2    ; "5 letras em ate 6 tentativas."
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #403          ; linha 10, coluna 3
	loadn r1, #StrInstr3    ; "A cor de cada letra mostra o quao"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #443          ; linha 11, coluna 3
	loadn r1, #StrInstr4    ; "perto voce esta:"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2

	; Legenda: "[A]" verde + texto verde, "[B]" amarelo + texto amarelo,
	; "[C]" cinza + texto cinza. DesenhaPeca recebe o RESULTADO (1..3) em
	; r2 e o converte em cor sozinha. Depois CorDoResultado converte o
	; mesmo r2 em cor para o texto da explicacao.
	loadn r0, #524          ; linha 13, coluna 4
	loadn r1, #'A'          ; letra da pecinha
	loadn r2, #3            ; resultado 3 = verde
	call DesenhaPeca        ; desenha "[A]" em verde (r2 continua = 3)
	loadn r0, #529          ; linha 13, coluna 9
	loadn r1, #StrInstrVerde  ; r1 <- endereco de StrInstrVerde
	call CorDoResultado     ; r2 <- cor verde
	call ImprimeStr         ; "certa, no lugar certo"

	loadn r0, #604          ; linha 15, coluna 4
	loadn r1, #'B'          ; r1 <- 'B'
	loadn r2, #2            ; resultado 2 = amarelo
	call DesenhaPeca        ; "[B]" amarelo
	loadn r0, #609          ; r0 <- 609
	loadn r1, #StrInstrAmar  ; r1 <- endereco de StrInstrAmar
	call CorDoResultado     ; r2 <- cor amarela
	call ImprimeStr         ; "existe, mas em outro lugar"

	loadn r0, #684          ; linha 17, coluna 4
	loadn r1, #'C'          ; r1 <- 'C'
	loadn r2, #1            ; resultado 1 = cinza
	call DesenhaPeca        ; "[C]" cinza
	loadn r0, #689          ; r0 <- 689
	loadn r1, #StrInstrCinza  ; r1 <- endereco de StrInstrCinza
	call CorDoResultado     ; r2 <- cor cinza
	call ImprimeStr         ; "nao existe na palavra"

	loadn r2, #0            ; volta para branco
	loadn r0, #803          ; linha 20, coluna 3
	loadn r1, #StrInstr5    ; "Digite sem acentos (ex.: AVIAO)."
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2

	loadn r0, #1006         ; linha 25, coluna 6
	loadn r1, #StrInstr6    ; "Pressione ENTER para comecar"
	load r2, CorDestaque    ; em vermelho, para chamar atencao
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2

	loadn r3, #13           ; r3 = 13 = codigo do ENTER
TelaInicial_Espera:         ; espera o ENTER. Cada leitura do teclado sem
	call digLetra           ;   tecla soma 1 na Semente (ver digLetra), entao o
	load r0, Letra          ;   tempo que a pessoa demora define a palavra.
	cmp r0, r3              ; foi ENTER?
	jne TelaInicial_Espera  ;   nao -> continua esperando

	pop r3                  ; devolve r0..r3 na ordem INVERSA do push
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou (main)


; ######################################################################
; ##                     SORTEIO DA PALAVRA                           ##
; ######################################################################
;   O que faz: Segredo <- Respostas[ Semente mod NRespostas ]
;   Por que funciona: o processador nao tem gerador de numeros
;   aleatorios, mas a Semente conta quantas vezes o teclado foi lido sem
;   tecla. Isso depende do tempo que a pessoa demora para apertar, que e'
;   imprevisivel -> o resto da divisao por 500 vira um indice "aleatorio".
;
;   Cada palavra da lista ocupa 6 palavras de memoria (5 letras + '\0'),
;   entao a palavra de indice i comeca em Respostas + 6*i.
;   ex.: Semente = 1234 -> indice = 1234 mod 500 = 234
;        endereco = Respostas + 6*234 = Respostas + 1404
; ======================================================================
SorteiaPalavra:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

	load r0, Semente        ; r0 = Semente
	load r1, NRespostas     ; r1 = quantidade de palavras sorteaveis (500)
	mod r0, r0, r1          ; r0 = Semente mod 500  -> indice de 0 a 499
	loadn r1, #6            ; cada palavra ocupa 6 posicoes
	mul r0, r0, r1          ; r0 = indice * 6 = deslocamento
	loadn r1, #Respostas    ; r1 = endereco da 1a palavra da lista
	add r1, r1, r0          ; r1 = endereco da palavra sorteada (ORIGEM)

	loadn r2, #Segredo      ; r2 = endereco de Segredo (DESTINO)
	loadn r3, #6            ; r3 = contador: copia 6 posicoes (com o '\0')
SorteiaPalavra_Loop:        ; copia uma posicao por volta:
	loadi r4, r1            ;   r4 <- M[r1]   (le uma letra da lista)
	storei r2, r4           ;   M[r2] <- r4   (grava no Segredo)
	inc r1                  ;   avanca a origem
	inc r2                  ;   avanca o destino
	dec r3                  ;   contador - 1  (liga a flag zero quando chega a 0)
	jnz SorteiaPalavra_Loop ;   ainda nao copiou as 6 -> repete

	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; ######################################################################
; ##                  INICIO DE CADA PARTIDA                          ##
; ######################################################################
;   O que faz: zera LinhaAtual e EstadoTecla[], limpa a tela e desenha
;              titulo, tabuleiro vazio (6 x 5 casas), teclado, ajuda e
;              placar.
; ======================================================================
IniciaJogo:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

	loadn r0, #0            ; r0 <- 0
	store LinhaAtual, r0    ; comeca na tentativa 0

	loadn r1, #EstadoTecla  ; r1 = endereco de EstadoTecla[0]
	loadn r2, #26           ; r2 = contador: 26 letras
IniciaJogo_Zera:            ; EstadoTecla[0..25] = 0  (teclado todo branco)
	storei r1, r0           ;   M[r1] <- 0
	inc r1                  ;   proxima letra
	dec r2                  ; r2 = r2 - 1
	jnz IniciaJogo_Zera     ;   repete 26 vezes

	call ApagaTela          ; chama ApagaTela: limpa a tela inteira
	call DesenhaTitulo      ; chama DesenhaTitulo: desenha "T E R M O" colorido

	; Tabuleiro vazio: dois lacos encaixados (linha 0..5 e coluna 0..4),
	; desenhando "[ ]" em branco em cada casa.
	;   para r0 = 0..5:  para r1 = 0..4:  DesenhaCelula(r0, r1, ' ', branco)
	loadn r0, #0            ; r0 = linha do tabuleiro
IniciaJogo_Linha:
	loadn r1, #0            ; r1 = coluna do tabuleiro
IniciaJogo_Coluna:
	loadn r2, #' '          ; r2 = caractere: espaco (casa vazia)
	loadn r3, #0            ; r3 = cor: branco
	call DesenhaCelula      ; desenha "[ ]" na casa (r0, r1)
	inc r1                  ; proxima coluna
	loadn r4, #5            ; r4 <- 5
	cmp r1, r4              ; ja' desenhou as 5 colunas?
	jne IniciaJogo_Coluna   ;   nao -> proxima casa da mesma linha
	inc r0                  ; proxima linha
	loadn r4, #6            ; r4 <- 6
	cmp r0, r4              ; ja' desenhou as 6 linhas?
	jne IniciaJogo_Linha    ;   nao -> proxima linha

	call DesenhaTeclado     ; teclado QWERTY (todo branco, pois foi zerado)

	loadn r0, #962          ; linha 24, coluna 2
	loadn r1, #StrAjuda     ; "ENTER confirma | BACKSPACE ou - apaga"
	loadn r2, #1            ; resultado 1 ...
	call CorDoResultado     ;   ... = cor cinza (texto discreto)
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2

	call DesenhaPlacar      ; "Jogos: 000   Vitorias: 000"

	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; #####################################################
; ##              LEITURA DA TENTATIVA               ##
; #####################################################
;   O que faz: deixa o jogador escrever na linha LinhaAtual.
;     - letras entram da esquerda para a direita (no maximo 5)
;     - minusculas viram maiusculas
;     - BACKSPACE, DELETE ou '-' apagam a ultima letra
;     - ENTER so' e aceito com 5 letras E palavra no dicionario;
;       senao aparece um aviso e o jogador continua editando
;     - qualquer outra tecla e ignorada
;   Saida: Tentativa[0..4] com a palavra valida.
;   Variavel local: r5 = quantas letras ja foram digitadas (0..5).
;                   Tambem e a coluna onde a proxima letra vai entrar.
;
;   Exemplo (linha 0):  digita 'c','a','s'  -> [C] [A] [S] [_] [ ]   r5 = 3
;                       BACKSPACE           -> [C] [A] [_] [ ] [ ]   r5 = 2
; ======================================================================
LeTentativa:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha

	loadn r5, #0            ; nenhuma letra digitada ainda
	call DesenhaCursor      ; mostra '_' na primeira casa

LeTentativa_Loop:           ; <- volta aqui a cada tecla
	call digLetra           ; espera uma tecla -> Letra
	call ApagaMensagem      ; qualquer tecla limpa o aviso anterior (linha 16)
	load r0, Letra          ; r0 = codigo da tecla

	; ---- teclas especiais ----
	loadn r1, #13           ; ENTER?
	cmp r0, r1              ; compara r0 com r1
	jeq LeTentativa_Enter   ; se igual, vai para LeTentativa_Enter
	loadn r1, #8            ; BACKSPACE?
	cmp r0, r1              ; compara r0 com r1
	jeq LeTentativa_Apaga   ; se igual, vai para LeTentativa_Apaga
	loadn r1, #127          ; DELETE
	cmp r0, r1              ; compara r0 com r1
	jeq LeTentativa_Apaga   ; se igual, vai para LeTentativa_Apaga
	loadn r1, #'-'          ; '-' tambem apaga (o simulador do pacote
	cmp r0, r1              ;  Windows nao repassa o BACKSPACE)
	jeq LeTentativa_Apaga   ; se igual, vai para LeTentativa_Apaga

	; ---- minuscula -> maiuscula ----
	; Na tabela ASCII 'a' = 97 e 'A' = 65: a diferenca e sempre 32.
	; ex.: 'c' (99) - 32 = 67 = 'C'
	loadn r1, #'a'          ; r1 <- 'a'
	cmp r0, r1              ; compara r0 com r1
	jle LeTentativa_TestaLetra   ; codigo < 'a': nao e minuscula, testa abaixo
	loadn r1, #'z'          ; r1 <- 'z'
	cmp r0, r1              ; compara r0 com r1
	jgr LeTentativa_Loop         ; codigo > 'z': nao e letra -> ignora
	loadn r1, #32                ; e' minuscula ('a'..'z'):
	sub r0, r0, r1               ;   r0 = r0 - 32 -> maiuscula

LeTentativa_TestaLetra:     ; aqui so passam codigos que podem ser 'A'..'Z'
	loadn r1, #'A'          ; r1 <- 'A'
	cmp r0, r1              ; compara r0 com r1
	jle LeTentativa_Loop    ; menor que 'A' (ex.: '1', espaco) -> ignora
	loadn r1, #'Z'          ; r1 <- 'Z'
	cmp r0, r1              ; compara r0 com r1
	jgr LeTentativa_Loop    ; maior que 'Z' (ex.: '[') -> ignora

	loadn r1, #5            ; r1 <- 5
	cmp r5, r1              ; compara r5 com r1
	jeq LeTentativa_Loop    ; linha ja' tem 5 letras -> ignora a 6a

	; ---- guarda a letra: Tentativa[r5] = letra ----
	loadn r1, #Tentativa    ; r1 = endereco de Tentativa[0]
	add r1, r1, r5          ; r1 = endereco de Tentativa[r5]
	storei r1, r0           ; M[r1] <- letra

	; ---- desenha a letra em branco na casa (LinhaAtual, r5) ----
	mov r2, r0              ; r2 = caractere
	load r0, LinhaAtual     ; r0 = linha do tabuleiro
	mov r1, r5              ; r1 = coluna
	loadn r3, #0            ; r3 = cor branca (ainda nao avaliada)
	call DesenhaCelula      ; ex.: "[C]"

	inc r5                  ; uma letra a mais
	call DesenhaCursor      ; '_' na proxima casa (se ainda houver)
	jmp LeTentativa_Loop    ; espera a proxima tecla

LeTentativa_Apaga:          ; ---- apagar a ultima letra ----
	loadn r1, #0            ; r1 <- 0
	cmp r5, r1              ; compara r5 com r1
	jeq LeTentativa_Loop    ; linha vazia: nada para apagar

	load r0, LinhaAtual     ; r0 = linha (para DesenhaCelula)
	loadn r1, #5            ; r1 <- 5
	cmp r5, r1              ; linha cheia? entao nao existe cursor na casa r5
	jeq LeTentativa_ApagaLetra  ; se igual, vai para LeTentativa_ApagaLetra
	mov r1, r5              ; senao, apaga o cursor '_' da casa r5:
	loadn r2, #' '          ;   desenha "[ ]" no lugar de "[_]"
	loadn r3, #0            ; r3 <- 0
	call DesenhaCelula      ; chama DesenhaCelula: desenha "[c]" na casa (r0, r1)
LeTentativa_ApagaLetra:
	dec r5                  ; uma letra a menos
	call DesenhaCursor      ; o cursor '_' cobre a letra apagada
	jmp LeTentativa_Loop    ; vai para LeTentativa_Loop

LeTentativa_Enter:          ; ---- ENTER ----
	loadn r1, #5            ; r1 <- 5
	cmp r5, r1              ; compara r5 com r1
	jne LeTentativa_Incompleta   ; menos de 5 letras -> aviso

	call BuscaDicionario    ; r0 <- 1 se Tentativa esta no dicionario
	loadn r1, #1            ; r1 <- 1
	cmp r0, r1              ; compara r0 com r1
	jeq LeTentativa_Fim     ; palavra valida -> sai da rotina

	loadn r1, #StrNaoAceita ; palavra invalida: aviso vermelho centralizado
	load r2, CorDestaque    ; r2 <- CorDestaque
	call MostraMensagem     ; chama MostraMensagem: aviso centralizado na linha 16
	jmp LeTentativa_Loop    ; continua editando (a tentativa NAO e' gasta)

LeTentativa_Incompleta:
	loadn r1, #StrFaltam    ; "Digite as 5 letras!"
	load r2, CorDestaque    ; r2 <- CorDestaque
	call MostraMensagem     ; chama MostraMensagem: aviso centralizado na linha 16
	jmp LeTentativa_Loop    ; vai para LeTentativa_Loop

LeTentativa_Fim:
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; ----------------------------------------------------------------------
;   DesenhaCursor: desenha "[_]" na casa r5 da linha atual, mas so se
;   r5 < 5 (com a linha cheia nao ha onde mostrar o cursor).
;   Entrada: r5 = coluna
; ----------------------------------------------------------------------
DesenhaCursor:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha

	loadn r1, #5            ; r1 <- 5
	cmp r5, r1              ; compara r5 com r1
	jeq DesenhaCursor_Fim   ; r5 = 5: linha cheia, nao desenha nada
	load r0, LinhaAtual     ; r0 = linha
	mov r1, r5              ; r1 = coluna
	loadn r2, #'_'          ; r2 = caractere do cursor
	loadn r3, #0            ; r3 = branco
	call DesenhaCelula      ; "[_]"

DesenhaCursor_Fim:
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; ######################################################################
; ##                     BUSCA NO DICIONARIO                          ##
; ######################################################################
;   O que faz: procura a Tentativa na lista Dicionario (3266 palavras).
;   Saida: r0 = 1 se achou, r0 = 0 se nao achou.
;   Como: BUSCA LINEAR. Compara a tentativa com a 1a palavra da lista,
;   depois com a 2a, ... Na comparacao de duas palavras, assim que uma
;   letra e diferente ja pula para a proxima palavra (nao precisa
;   olhar o resto).
;
;   Pseudocodigo:
;       p = Dicionario; restam = NDicionario
;       enquanto restam > 0:
;           se p[0..4] == Tentativa[0..4]: devolve 1
;           p = p + 6; restam = restam - 1
;       devolve 0
;   
; ======================================================================
BuscaDicionario:
	push r1                 ; r0 nao e salvo: e a resposta da rotina
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha
	push r6                 ; guarda r6 na pilha
	push r7                 ; guarda r7 na pilha

	loadn r1, #Dicionario   ; r1 = endereco da palavra da lista sendo testada
	load r2, NDicionario    ; r2 = quantas palavras ainda faltam testar
	loadn r7, #6            ; r7 = 6 = distancia entre uma palavra e a proxima

BuscaDicionario_Palavra:    ; ---- testa a palavra que comeca em r1 ----
	loadn r3, #0            ; r3 <- 0
	cmp r2, r3              ; compara r2 com r3
	jeq BuscaDicionario_NaoAchou ; acabou a lista -> nao achou

	loadn r3, #0            ; r3 = i = indice da letra (0..4)
BuscaDicionario_Letra:
	loadn r4, #Tentativa    ; r4 <- endereco de Tentativa
	add r4, r4, r3          ; r4 = endereco de Tentativa[i]
	loadi r5, r4            ; r5 = Tentativa[i]
	add r4, r1, r3          ; r4 = endereco de Palavra[i]
	loadi r6, r4            ; r6 = Palavra[i]
	cmp r5, r6              ; compara r5 com r6
	jne BuscaDicionario_Proxima  ; letra diferente -> nao e esta palavra
	inc r3                  ; letra igual -> compara a proxima letra
	loadn r4, #5            ; r4 <- 5
	cmp r3, r4              ; compara r3 com r4
	jne BuscaDicionario_Letra    ; ainda nao comparou as 5

	loadn r0, #1            ; as 5 letras bateram: ACHOU
	jmp BuscaDicionario_Sai  ; vai para BuscaDicionario_Sai

BuscaDicionario_Proxima:
	add r1, r1, r7          ; r1 = endereco da proxima palavra (+6)
	dec r2                  ; uma palavra a menos para testar
	jmp BuscaDicionario_Palavra  ; vai para BuscaDicionario_Palavra

BuscaDicionario_NaoAchou:
	loadn r0, #0            ; resposta: nao achou

BuscaDicionario_Sai:
	pop r7                  ; recupera r7 da pilha
	pop r6                  ; recupera r6 da pilha
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	rts                     ; volta para quem chamou


; ################################################
; ##         AVALIACAO DA TENTATIVA             ##
; ################################################
;   O que faz: preenche Resultado[0..4] comparando Tentativa com Segredo.
;
;   PASSO 1 (verdes): para cada posicao i:
;       se Tentativa[i] == Segredo[i]:  Resultado[i] = 3 (verde)
;                                       Usado[i] = 1 (letra do segredo gasta)
;       senao:                          Resultado[i] = 1 (cinza, por enquanto)
;                                       Usado[i] = 0
;   PASSO 2 (amarelos): para cada posicao i que nao ficou verde:
;       procura uma posicao j do Segredo com Usado[j] == 0 e
;       Segredo[j] == Tentativa[i]. Se achar:
;                                       Resultado[i] = 2 (amarela)
;                                       Usado[j] = 1 (gasta essa letra)
;       Se nao achar, a letra continua cinza.
;
;   POR QUE O VETOR "Usado"? Por causa das letras repetidas.
;   Exemplo: Segredo = G A S T O, Tentativa = S A L S A
;     Passo 1: so' o A da posicao 1 bate      -> S A L S A
;                                                . V . . .
;              Usado = [0,1,0,0,0]  (o A do segredo foi gasto)
;     Passo 2: S (i=0): acha o S do segredo (j=2), livre -> AMARELA,
;                       Usado = [0,1,1,0,0]
;              L (i=2): nao existe no segredo           -> cinza
;              S (i=3): o unico S do segredo ja' foi gasto -> CINZA
;              A (i=4): o unico A do segredo ja' foi gasto -> CINZA
;     Resultado final: [S]amarela [A]verde [L]cinza [S]cinza [A]cinza
;   Sem o vetor Usado, o segundo S e o ultimo A ficariam amarelos, o que
;   daria a impressao (errada) de que o segredo tem dois S e dois A.
;
;   Por que os verdes vem antes? Para que um verde nunca perca a letra
;   para um amarelo que apareceu antes na palavra.
;   ex.: Segredo = TERMO, Tentativa = ERROR (E R R O R)
;        o R do meio (i=2) e' verde e gasta o unico R do segredo, entao o
;        R da posicao 1 e o da posicao 4 ficam cinza (nao amarelos).
;        Resultado: [E]amarela [R]cinza [R]verde [O]amarela [R]cinza
;
;   Registradores: r0 = i, r1 = j, r2 = Tentativa[i], r3 = Segredo[...],
;                  r4 = &Resultado[i], r5 = &Usado[...], r6/r7 = auxiliares
; ======================================================================
AvaliaTentativa:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha
	push r6                 ; guarda r6 na pilha
	push r7                 ; guarda r7 na pilha

; ---- Passo 1: verdes ----
	loadn r0, #0            ; i = 0
AvaliaTentativa_P1:
	loadn r1, #Tentativa    ; r1 <- endereco de Tentativa
	add r1, r1, r0          ; r1 = &Tentativa[i]
	loadi r2, r1            ; r2 = Tentativa[i]
	loadn r1, #Segredo      ; r1 <- endereco de Segredo
	add r1, r1, r0          ; r1 = &Segredo[i]
	loadi r3, r1            ; r3 = Segredo[i]

	loadn r4, #Resultado    ; r4 <- endereco de Resultado
	add r4, r4, r0          ; r4 = &Resultado[i]
	loadn r5, #Usado        ; r5 <- endereco de Usado
	add r5, r5, r0          ; r5 = &Usado[i]

	cmp r2, r3              ; mesma letra na mesma posicao?
	jne AvaliaTentativa_P1_Nao  ; se diferente, vai para AvaliaTentativa_P1_Nao
	loadn r6, #3            ;   sim: Resultado[i] = 3 (verde)
	storei r4, r6           ; M[r4] <- r6
	loadn r6, #1            ;        Usado[i] = 1 (letra do segredo gasta)
	storei r5, r6           ; M[r5] <- r6
	jmp AvaliaTentativa_P1_Prox  ; vai para AvaliaTentativa_P1_Prox
AvaliaTentativa_P1_Nao:
	loadn r6, #1            ;   nao: Resultado[i] = 1 (cinza por enquanto;
	storei r4, r6           ;        o passo 2 pode virar amarela)
	loadn r6, #0            ;        Usado[i] = 0 (letra do segredo livre)
	storei r5, r6           ; M[r5] <- r6
AvaliaTentativa_P1_Prox:
	inc r0                  ; i = i + 1
	loadn r6, #5            ; r6 <- 5
	cmp r0, r6              ; compara r0 com r6
	jne AvaliaTentativa_P1  ; repete para i = 0..4

; ---- Passo 2: amarelos ----
	loadn r0, #0            ; i = 0
AvaliaTentativa_P2:
	loadn r4, #Resultado    ; r4 <- endereco de Resultado
	add r4, r4, r0          ; r4 = &Resultado[i]
	loadi r6, r4            ; r6 = Resultado[i]
	loadn r7, #3            ; r7 <- 3
	cmp r6, r7              ; compara r6 com r7
	jeq AvaliaTentativa_P2_Prox     ; ja' e' verde: nao mexe

	loadn r1, #Tentativa    ; r1 <- endereco de Tentativa
	add r1, r1, r0          ; r1 <- r1 + r0
	loadi r2, r1            ; r2 = Tentativa[i]

	loadn r1, #0            ; j = 0  (percorre o Segredo)
AvaliaTentativa_P2_J:
	loadn r5, #Usado        ; r5 <- endereco de Usado
	add r5, r5, r1          ; r5 = &Usado[j]
	loadi r6, r5            ; r6 = Usado[j]
	loadn r7, #1            ; r7 <- 1
	cmp r6, r7              ; compara r6 com r7
	jeq AvaliaTentativa_P2_ProxJ    ; letra j do segredo ja' gasta: pula

	loadn r3, #Segredo      ; r3 <- endereco de Segredo
	add r3, r3, r1          ; r3 <- r3 + r1
	loadi r3, r3            ; r3 = Segredo[j]
	cmp r2, r3              ; compara r2 com r3
	jne AvaliaTentativa_P2_ProxJ    ; letra diferente: tenta o proximo j

	loadn r6, #2            ; ACHOU em outra posicao e livre:
	storei r4, r6           ;   Resultado[i] = 2 (amarela)
	loadn r6, #1            ;   Usado[j] = 1 (gasta essa letra do segredo)
	storei r5, r6           ; M[r5] <- r6
	jmp AvaliaTentativa_P2_Prox     ; para de procurar (um amarelo por letra)

AvaliaTentativa_P2_ProxJ:
	inc r1                  ; j = j + 1
	loadn r6, #5            ; r6 <- 5
	cmp r1, r6              ; compara r1 com r6
	jne AvaliaTentativa_P2_J        ; repete para j = 0..4
	                        ; (se sair daqui, nao achou: continua cinza)

AvaliaTentativa_P2_Prox:
	inc r0                  ; i = i + 1
	loadn r6, #5            ; r6 <- 5
	cmp r0, r6              ; compara r0 com r6
	jne AvaliaTentativa_P2  ; repete para i = 0..4

	pop r7                  ; recupera r7 da pilha
	pop r6                  ; recupera r6 da pilha
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; ######################################################################
; ##              PINTURA DA TENTATIVA + TECLADO                      ##
; ######################################################################
;   O que faz, para cada coluna i = 0..4:
;     1) redesenha a casa i da linha atual com a cor do Resultado[i]
;     2) atualiza o teclado: EstadoTecla[letra] = max(EstadoTecla, Resultado)
;        (uma letra que jaa foi verde continua verde no teclado mesmo se
;         depois aparecer cinza, como na letra repetida do exemplo SALSA)
;     3) espera um pouquinho -> efeito de "revelar" uma por uma
;   No final redesenha o teclado inteiro com as novas cores.
;   Registradores: r1 = coluna i, r4 = letra, r5 = resultado
; ======================================================================
PintaTentativa:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha
	push r6                 ; guarda r6 na pilha

	loadn r1, #0            ; i = 0
PintaTentativa_Loop:
	loadn r4, #Tentativa    ; r4 <- endereco de Tentativa
	add r4, r4, r1          ; r4 <- r4 + r1
	loadi r4, r4            ; r4 = Tentativa[i] (a letra)
	loadn r5, #Resultado    ; r5 <- endereco de Resultado
	add r5, r5, r1          ; r5 <- r5 + r1
	loadi r5, r5            ; r5 = Resultado[i] (1, 2 ou 3)

	mov r2, r5              ; r2 = resultado ...
	call CorDoResultado     ;   ... vira cor: r2 = TabelaCor[resultado]
	mov r3, r2              ; r3 = cor
	mov r2, r4              ; r2 = letra
	load r0, LinhaAtual     ; r0 = linha  (r1 ja e a coluna)
	call DesenhaCelula      ; ex.: "[S]" amarelo

	; EstadoTecla[letra - 'A'] = max(EstadoTecla[letra - 'A'], resultado)
	loadn r6, #'A'          ; r6 <- 'A'
	sub r6, r4, r6          ; r6 = letra - 'A'  (ex.: 'S' - 'A' = 18)
	loadn r0, #EstadoTecla  ; r0 <- endereco de EstadoTecla
	add r0, r0, r6          ; r0 = &EstadoTecla[letra - 'A']
	loadi r6, r0            ; r6 = estado atual da tecla
	cmp r5, r6              ; compara r5 com r6
	jle PintaTentativa_NaoMelhora   ; resultado novo MENOR: mantem o antigo
	storei r0, r5           ; resultado novo maior ou igual: grava
PintaTentativa_NaoMelhora:

	loadn r0, #120          ; pausa de 120 * 100 voltas ...
	call Delay              ;   ... para as casas aparecerem uma de cada vez

	inc r1                  ; proxima coluna
	loadn r6, #5            ; r6 <- 5
	cmp r1, r6              ; compara r1 com r6
	jne PintaTentativa_Loop ; repete para as 5 colunas

	call DesenhaTeclado     ; teclado com as cores atualizadas

	pop r6                  ; recupera r6 da pilha
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; ----------------------------------------------------------------------
;   ContaVerdes: r0 <- quantas posicoes tem Resultado == 3 (verde).
;   Se der 5, o jogador acertou a palavra. (r0 e' a resposta: nao e'
;   salvo na pilha.)
; ----------------------------------------------------------------------
ContaVerdes:
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

	loadn r0, #0            ; contador de verdes = 0
	loadn r1, #Resultado    ; r1 = &Resultado[0]
	loadn r2, #5            ; r2 = 5 posicoes para olhar
	loadn r4, #3            ; r4 = 3 = codigo do verde
ContaVerdes_Loop:
	loadi r3, r1            ; r3 = Resultado[i]
	cmp r3, r4              ; compara r3 com r4
	jne ContaVerdes_Prox    ; nao e' verde: nao conta
	inc r0                  ; e' verde: conta mais um
ContaVerdes_Prox:
	inc r1                  ; proxima posicao
	dec r2                  ; r2 = r2 - 1
	jnz ContaVerdes_Loop    ; repete 5 vezes

	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	rts                     ; volta para quem chamou


; ######################################################################
; ##                     ROTINAS DE DESENHO                           ##
; ######################################################################

; ----------------------------------------------------------------------
;   DesenhaCelula: desenha "[c]" numa casa do tabuleiro.
;   Entrada: r0 = linha do tabuleiro (0..5), r1 = coluna (0..4),
;            r2 = caractere, r3 = cor.
;   Conta da posicao do '[':
;       a casa (0,0) fica na linha 4, coluna 10 da tela -> 40*4+10 = 170
;       cada linha do tabuleiro desce 2 linhas da tela  -> + 80 * linha
;       cada casa ocupa 4 colunas: '[', letra, ']', espaco -> + 4 * coluna
;       posicao = 170 + 80*linha + 4*coluna
;   ex.: linha 2, coluna 3 -> 170 + 160 + 12 = 342 (linha 8, coluna 22)
; ----------------------------------------------------------------------
DesenhaCelula:
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha
	push r6                 ; guarda r6 na pilha

	loadn r4, #80           ; r4 <- 80
	mul r4, r0, r4          ; r4 = 80 * linha
	loadn r5, #4            ; r5 <- 4
	mul r5, r1, r5          ; r5 = 4 * coluna
	add r4, r4, r5          ; r4 = 80*linha + 4*coluna
	loadn r5, #170          ; r5 <- 170
	add r4, r4, r5          ; r4 = posicao do '['

	loadn r6, #'['          ; r6 <- '['
	add r6, r6, r3          ; r6 = '[' + cor
	outchar r6, r4          ; tela[r4] <- '['
	inc r4                  ; r4 = r4 + 1
	add r6, r2, r3          ; r6 = caractere + cor
	outchar r6, r4          ; tela[r4+1] <- caractere
	inc r4                  ; r4 = r4 + 1
	loadn r6, #']'          ; r6 <- ']'
	add r6, r6, r3          ; r6 = ']' + cor
	outchar r6, r4          ; tela[r4+2] <- ']'

	pop r6                  ; recupera r6 da pilha
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   DesenhaPeca: desenha "[c]" numa posicao qualquer da tela
;   Entrada: r0 = posicao, r1 = caractere, r2 = resultado (0..3)
;   O resultado e' convertido em cor aqui dentro, mas r2 e' restaurado
;   no final
; ----------------------------------------------------------------------
DesenhaPeca:
	push r0                 ; guarda r0 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha

	call CorDoResultado     ; r2 = cor
	loadn r3, #'['          ; r3 <- '['
	add r3, r3, r2          ; r3 <- r3 + r2
	outchar r3, r0          ; '['
	inc r0                  ; r0 = r0 + 1
	add r3, r1, r2          ; r3 <- r1 + r2
	outchar r3, r0          ; caractere
	inc r0                  ; r0 = r0 + 1
	loadn r3, #']'          ; r3 <- ']'
	add r3, r3, r2          ; r3 <- r3 + r2
	outchar r3, r0          ; ']'

	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   MarcaLinhaAtual: desenha '>' (vermelho) na frente da linha da vez e
;   apaga a seta da linha anterior.
;   Conta: a seta da linha 0 fica na linha 4, coluna 8 da tela = 168;
;          cada linha do tabuleiro soma 80.  ex.: LinhaAtual = 2 -> 328
;   Na linha 0, "apagar a anterior" escreve um espaco em 168 - 80 = 88
;   (linha 2 da tela, que fica vazia), entao nao faz mal.
; ----------------------------------------------------------------------
MarcaLinhaAtual:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha

	load r0, LinhaAtual     ; r0 <- LinhaAtual
	loadn r1, #80           ; r1 <- 80
	mul r0, r0, r1          ; r0 = 80 * LinhaAtual
	loadn r1, #168          ; r1 <- 168
	add r0, r0, r1          ; r0 = posicao da seta desta linha

	loadn r1, #80           ; r1 <- 80
	sub r1, r0, r1          ; r1 = posicao da seta da linha anterior
	loadn r2, #' '          ; r2 <- ' '
	outchar r2, r1          ; apaga a seta antiga

	loadn r2, #'>'          ; r2 <- '>'
	load r1, CorDestaque    ; r1 <- CorDestaque
	add r2, r2, r1          ; r2 = '>' + vermelho
	outchar r2, r0          ; desenha a seta nova

	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   DesenhaTitulo: escreve "T E R M O" na linha 1, alternando as cores
;   verde / amarelo nas letras: T(verde) E(amarelo) R(verde) M(amarelo)
;   O(verde). Os espacos nao sao pintados nem trocam a cor.
;   Truque para alternar entre 3 e 2: r3 = 5 - r3  (5-3 = 2, 5-2 = 3).
; ----------------------------------------------------------------------
DesenhaTitulo:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

	loadn r0, #55           ; linha 1, coluna 15
	loadn r1, #StrTitulo    ; r1 = endereco do texto
	loadn r3, #3            ; r3 = resultado da cor atual (comeca verde)
DesenhaTitulo_Loop:
	loadi r4, r1            ; r4 = caractere atual
	loadn r2, #0            ; r2 <- 0
	cmp r4, r2              ; compara r4 com r2
	jeq DesenhaTitulo_Fim   ; '\0': fim do texto
	loadn r2, #' '          ; r2 <- ' '
	cmp r4, r2              ; compara r4 com r2
	jeq DesenhaTitulo_Prox  ; espaco: so' avanca (a tela ja esta limpa)
	mov r2, r3              ; r2 <- r3
	call CorDoResultado     ; r2 = cor (verde ou amarela)
	add r4, r4, r2          ; caractere + cor
	outchar r4, r0          ; tela[r0] <- r4
	loadn r2, #5            ; alterna a cor para a proxima letra:
	sub r3, r2, r3          ;   r3 = 5 - r3
DesenhaTitulo_Prox:
	inc r0                  ; proxima coluna
	inc r1                  ; proximo caractere
	jmp DesenhaTitulo_Loop  ; vai para DesenhaTitulo_Loop
DesenhaTitulo_Fim:
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   DesenhaTeclado: desenha as 3 fileiras do teclado QWERTY
;   (linhas 18, 20 e 22), deslocadas como num teclado de verdade.
; ----------------------------------------------------------------------
DesenhaTeclado:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha

	loadn r0, #730          ; linha 18, coluna 10
	loadn r1, #StrTeclado1  ; "Q W E R T Y U I O P"
	call ImprimeTeclas      ; chama ImprimeTeclas: escreve uma fileira do teclado
	loadn r0, #811          ; linha 20, coluna 11
	loadn r1, #StrTeclado2  ; "A S D F G H J K L"
	call ImprimeTeclas      ; chama ImprimeTeclas: escreve uma fileira do teclado
	loadn r0, #893          ; linha 22, coluna 13
	loadn r1, #StrTeclado3  ; "Z X C V B N M"
	call ImprimeTeclas      ; chama ImprimeTeclas: escreve uma fileira do teclado

	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   ImprimeTeclas: escreve a string r1 a partir da posicao r0, pintando
;   cada letra com  TabelaCor[ EstadoTecla[letra - 'A'] ].
;   Sao DUAS consultas a vetores seguidas (uma tabela dentro da outra):
;   ex.: letra 'S' -> EstadoTecla[18] = 2 -> TabelaCor[2] = amarelo
;   Os espacos sao pulados (so' avancam a posicao).
; ----------------------------------------------------------------------
ImprimeTeclas:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

ImprimeTeclas_Loop:
	loadi r2, r1            ; r2 = caractere
	loadn r3, #0            ; r3 <- 0
	cmp r2, r3              ; compara r2 com r3
	jeq ImprimeTeclas_Fim   ; '\0': acabou a fileira
	loadn r3, #' '          ; r3 <- ' '
	cmp r2, r3              ; compara r2 com r3
	jeq ImprimeTeclas_Prox  ; espaco: pula

	loadn r3, #'A'          ; r3 <- 'A'
	sub r3, r2, r3          ; r3 = letra - 'A' (0..25)
	loadn r4, #EstadoTecla  ; r4 <- endereco de EstadoTecla
	add r4, r4, r3          ; r4 <- r4 + r3
	loadi r4, r4            ; r4 = EstadoTecla[letra - 'A'] (0..3)
	loadn r3, #TabelaCor    ; r3 <- endereco de TabelaCor
	add r3, r3, r4          ; r3 <- r3 + r4
	loadi r3, r3            ; r3 = TabelaCor[estado] = cor
	add r2, r2, r3          ; letra + cor
	outchar r2, r0          ; tela[r0] <- r2

ImprimeTeclas_Prox:
	inc r0                  ; proxima posicao da tela
	inc r1                  ; proximo caractere da string
	jmp ImprimeTeclas_Loop  ; vai para ImprimeTeclas_Loop

ImprimeTeclas_Fim:
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   DesenhaPlacar: escreve "Jogos: 000   Vitorias: 000" na linha 28.
; ----------------------------------------------------------------------
DesenhaPlacar:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha

	loadn r2, #0            ; branco
	loadn r0, #1127         ; linha 28, coluna 7
	loadn r1, #StrJogos     ; "Jogos:"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #1134         ; coluna 14 (depois de "Jogos: ")
	load r1, Jogos          ; r1 = VALOR de Jogos (load, sem '#')
	call ImprimeNumero      ; ex.: 2 -> "002"

	loadn r0, #1140         ; linha 28, coluna 20
	loadn r1, #StrVitorias  ; "Vitorias:"
	call ImprimeStr         ; chama ImprimeStr: escreve a string r1 na posicao r0 com a cor r2
	loadn r0, #1150         ; coluna 30
	load r1, Vitorias       ; r1 <- Vitorias
	call ImprimeNumero      ; chama ImprimeNumero: escreve r1 com 3 digitos

	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   ImprimeNumero: escreve o numero r1 com 3 digitos na posicao r0,
;   na cor r2 (ex.: 7 -> "007", 42 -> "042").
;   Como separa os digitos: o ultimo digito e' (numero mod 10) e, depois
;   de dividir o numero por 10, o proximo digito aparece no lugar dele.
;   ex.: 42: 42 mod 10 = 2 -> escreve '2' na unidade;   42 / 10 = 4
;            4 mod 10 = 4  -> escreve '4' na dezena;     4 / 10 = 0
;            0 mod 10 = 0  -> escreve '0' na centena
;   Por isso escreve da direira para a esquerda.
; ----------------------------------------------------------------------
ImprimeNumero:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha
	push r6                 ; guarda r6 na pilha

	loadn r3, #10           ; r3 = 10 (divisor)
	loadn r5, #'0'          ; r5 = 48 = codigo ASCII do '0'
	inc r0                  ; r0 = r0 + 1
	inc r0                  ; r0 = posicao da unidade (2 casas a direita)
	loadn r6, #3            ; r6 = contador: 3 digitos
ImprimeNumero_Loop:
	mod r4, r1, r3          ; r4 = numero mod 10 = ultimo digito
	div r1, r1, r3          ; r1 = numero / 10   (tira o ultimo digito)
	add r4, r4, r5          ; digito -> caractere: '0' + digito
	add r4, r4, r2          ; + cor
	outchar r4, r0          ; tela[r0] <- r4
	dec r0                  ; uma casa para a esquerda
	dec r6                  ; r6 = r6 - 1
	jnz ImprimeNumero_Loop  ; repete 3 vezes

	pop r6                  ; recupera r6 da pilha
	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   MostraMensagem: escreve a string r1, na cor r2, CENTRALIZADA na
;   linha 16 (posicoes 640..679), depois de limpar essa linha.
;   Centralizar: coluna = (40 - tamanho) / 2
;   ex.: "Palavra nao aceita" tem 18 letras -> (40-18)/2 = 11
;        -> posicao 640 + 11 = 651
; ----------------------------------------------------------------------
MostraMensagem:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha
	push r5                 ; guarda r5 na pilha

	call ApagaMensagem      ; limpa a linha 16

	mov r3, r1              ; r3 percorre a string para medir o tamanho
	loadn r0, #0            ; r0 = tamanho (contador)
MostraMensagem_Conta:
	loadi r4, r3            ; r4 = caractere
	loadn r5, #0            ; r5 <- 0
	cmp r4, r5              ; compara r4 com r5
	jeq MostraMensagem_Imprime  ; achou o '\0': terminou de contar
	inc r0                  ; mais um caractere
	inc r3                  ; r3 = r3 + 1
	jmp MostraMensagem_Conta  ; vai para MostraMensagem_Conta

MostraMensagem_Imprime:
	loadn r3, #40           ; r3 <- 40
	sub r0, r3, r0          ; r0 = 40 - tamanho
	loadn r3, #2            ; r3 <- 2
	div r0, r0, r3          ; r0 = (40 - tamanho) / 2 = coluna
	loadn r3, #640          ; 640 = 40*16 = inicio da linha 16
	add r0, r0, r3          ; r0 = posicao inicial
	call ImprimeStr         ; r1 = string e r2 = cor continuam os de entrada

	pop r5                  ; recupera r5 da pilha
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   ApagaMensagem: escreve 40 espacos na linha 16 (posicoes 640..679).
; ----------------------------------------------------------------------
ApagaMensagem:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha

	loadn r0, #640          ; inicio da linha 16
	loadn r1, #' '          ; espaco (cor 0)
	loadn r2, #40           ; 40 colunas
ApagaMensagem_Loop:
	outchar r1, r0          ; tela[r0] <- r1
	inc r0                  ; r0 = r0 + 1
	dec r2                  ; r2 = r2 - 1
	jnz ApagaMensagem_Loop  ; se nao deu zero, volta para ApagaMensagem_Loop

	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou


; #####################################
; ##        ROTINAS GENERICAS        ##
; #####################################

; ----------------------------------------------------------------------
;   CorDoResultado: r2 <- TabelaCor[r2]
;   Traduz um resultado (0 branco, 1 cinza, 2 amarelo, 3 verde) na cor
;   que vai nos bits 15..8 do outchar. ex.: r2 = 3 -> r2 = 57856 (verde)
; ----------------------------------------------------------------------
CorDoResultado:
	push r3                 ; guarda r3 na pilha
	loadn r3, #TabelaCor    ; r3 = endereco de TabelaCor[0]
	add r3, r3, r2          ; r3 = endereco de TabelaCor[r2]
	loadi r2, r3            ; r2 = TabelaCor[r2]
	pop r3                  ; recupera r3 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   ImprimeStr (igual ao do Hello4.asm da disciplina)
;   Entrada: r0 = posicao na tela, r1 = endereco da string, r2 = cor.
;   Escreve caractere por caractere ate' encontrar o '\0'.
; ----------------------------------------------------------------------
ImprimeStr:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha
	push r3                 ; guarda r3 na pilha
	push r4                 ; guarda r4 na pilha

	loadn r3, #'\0'         ; r3 = 0 = marca de fim de string
ImprimeStr_Loop:
	loadi r4, r1            ; r4 = caractere atual
	cmp r4, r3              ; compara r4 com r3
	jeq ImprimeStr_Sai      ; '\0': acabou
	add r4, r2, r4          ; caractere + cor
	outchar r4, r0          ; tela[r0] <- r4
	inc r0                  ; proxima posicao da tela
	inc r1                  ; proximo caractere
	jmp ImprimeStr_Loop     ; vai para ImprimeStr_Loop
ImprimeStr_Sai:
	pop r4                  ; recupera r4 da pilha
	pop r3                  ; recupera r3 da pilha
	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   ApagaTela
;   Escreve um espaco nas 1200 posicoes, de 1199 ate' 0.
;   Truque: o "dec" liga a flag zero quando r0 chega a 0 e o "outchar"
;   nao mexe nas flags, entao o "jnz" ainda enxerga o resultado do dec.
; ----------------------------------------------------------------------
ApagaTela:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha

	loadn r0, #1200         ; 1200 posicoes
	loadn r1, #' '          ; espaco
ApagaTela_Loop:
	dec r0                  ; 1199, 1198, ..., 0
	outchar r1, r0          ; tela[r0] <- ' '
	jnz ApagaTela_Loop      ; repete enquanto r0 nao chegou a 0

	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   digLetra (item 17 das "Dicas de Jogos" da disciplina)
;   O que faz: espera o jogador apertar uma tecla, guarda o codigo em
;   Letra e depois espera ele soltar a tecla.
;   Por que esperar soltar? O inchar devolve a tecla enquanto ela estiver
;   apertada; sem essa espera, uma unica apertada seria lida varias vezes
;   (ex.: "AAAAA" com um so' toque).
;   Bonus: a cada leitura sem tecla (255) soma 1 na Semente, que e'
;   usada no sorteio da palavra.
; ----------------------------------------------------------------------
digLetra:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
	push r2                 ; guarda r2 na pilha

	loadn r1, #255          ; 255 = codigo de "nenhuma tecla"
digLetra_Loop:
	load r2, Semente        ; Semente = Semente + 1
	inc r2                  ; r2 = r2 + 1
	store Semente, r2       ; Semente <- r2
	inchar r0               ; r0 <- tecla (ou 255)
	cmp r0, r1              ; compara r0 com r1
	jeq digLetra_Loop       ; nenhuma tecla ainda: continua esperando

	store Letra, r0         ; guarda a tecla apertada

digLetra_Solta:             ; espera soltar: le ate' voltar a dar 255
	inchar r0               ; r0 <- tecla (255 = nenhuma)
	cmp r0, r1              ; compara r0 com r1
	jne digLetra_Solta      ; se diferente, vai para digLetra_Solta

	pop r2                  ; recupera r2 da pilha
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

; ----------------------------------------------------------------------
;   Delay: pausa. Entrada: r0 = numero de voltas externas.
;   Total de voltas = r0 * 100.
;   ex.: r0 = 120 -> 12000 voltas do laco interno.
;   O tempo real depende da velocidade do simulador/FPGA.
; ----------------------------------------------------------------------
Delay:
	push r0                 ; guarda r0 na pilha
	push r1                 ; guarda r1 na pilha
Delay_Externo:
	loadn r1, #100          ; laco interno: 100 voltas
Delay_Interno:
	dec r1                  ; r1 = r1 - 1
	jnz Delay_Interno       ; se nao deu zero, volta para Delay_Interno
	dec r0                  ; laco externo: r0 voltas
	jnz Delay_Externo       ; se nao deu zero, volta para Delay_Externo
	pop r1                  ; recupera r1 da pilha
	pop r0                  ; recupera r0 da pilha
	rts                     ; volta para quem chamou

;======================================================================
;   LISTAS DE PALAVRAS
;======================================================================
;   Cada palavra = 5 letras + '\0' = 6 posicoes de memoria. Por isso a
;   palavra de indice i de uma lista comeca em  (inicio da lista) + 6*i.
;   Os acentos foram tirados (ex.: aviao, com til no segundo a, vira AVIAO)
;   porque o charmap do processador so tem os caracteres ASCII.
;
;   Respostas: palavras que podem ser SORTEADAS. Sao as mais frequentes
;     do portugues que sao verbetes do dicionario (sem plurais, nomes
;     proprios, estrangeirismos, palavroes e palavras gramaticais).
;     Estao embaralhadas, para o sorteio nao favorecer nenhum grupo.
;   Dicionario: palavras ACEITAS como tentativa (inclui as Respostas
;     e formas como plurais e verbos conjugados), em ordem alfabetica.
;
;   Fontes: lista de frequencia FrequencyWords (pt_br_50k) +
;           corretor ortografico pt_BR do LibreOffice.
;======================================================================
NRespostas  : var #1                ; quantas palavras podem ser sorteadas
static NRespostas + #0, #500
NDicionario : var #1                ; quantas palavras sao aceitas
static NDicionario + #0, #3266

; ---- Respostas: 500 palavras comuns que podem ser sorteadas ----
Respostas :
string "SOTAO"
string "SUICO"
string "MUSEU"
string "VIGOR"
string "PALCO"
string "TANTO"
string "NADAR"
string "HABIL"
string "VILAO"
string "RUIVO"
string "GENIO"
string "LEGAL"
string "FORNO"
string "ARENA"
string "TONTO"
string "HOMEM"
string "LIGAR"
string "LAPIS"
string "ZIPER"
string "TIGRE"
string "TREZE"
string "OBTER"
string "EXTRA"
string "MORTO"
string "BONDE"
string "TOCAR"
string "TUNEL"
string "SECAR"
string "SERVO"
string "MUMIA"
string "TRAIR"
string "ANDAR"
string "MANTO"
string "FEBRE"
string "IRMAO"
string "SONAR"
string "CALAR"
string "NORTE"
string "LOUCO"
string "CAPUZ"
string "ULTRA"
string "UMIDO"
string "SANTO"
string "FALAR"
string "POBRE"
string "VIDEO"
string "FENIX"
string "REFEM"
string "SABIO"
string "VAGAR"
string "PAGAR"
string "MORAL"
string "VALOR"
string "LUNAR"
string "SUPOR"
string "AVISO"
string "ENFIM"
string "MAFIA"
string "CANOA"
string "CHEFE"
string "PENAL"
string "NEVOA"
string "SITIO"
string "DOBRO"
string "LOIRO"
string "PATIO"
string "DISCO"
string "LESAO"
string "LAZER"
string "ALBUM"
string "GRAVE"
string "CLUBE"
string "DENTE"
string "PORCO"
string "LEITE"
string "PRAZO"
string "CORTE"
string "MUTUO"
string "SOLAR"
string "PULAR"
string "AREIA"
string "SUTIL"
string "RECEM"
string "COMUM"
string "FROTA"
string "ATRIZ"
string "BAILE"
string "CESTO"
string "POLVO"
string "VAGAO"
string "MOTIM"
string "PESAR"
string "BONUS"
string "BREGA"
string "FURIA"
string "JOVEM"
string "MAIOR"
string "VACUO"
string "GASTO"
string "DEPOR"
string "FORUM"
string "JULHO"
string "LONGE"
string "FURAR"
string "VAPOR"
string "TEDIO"
string "LIDAR"
string "IDOSO"
string "CACAR"
string "NENEM"
string "ACIDO"
string "ADIAR"
string "CIUME"
string "LICOR"
string "IDADE"
string "PRAIA"
string "FUSAO"
string "AEREO"
string "FLUXO"
string "LIMPO"
string "EPOCA"
string "VOTAR"
string "LORDE"
string "GALHO"
string "BOTAR"
string "LUTAR"
string "BURRO"
string "GANSO"
string "POUCO"
string "BRISA"
string "FEROZ"
string "LONGO"
string "DUETO"
string "RAZAO"
string "VITAL"
string "ABRIL"
string "RIGOR"
string "PISAR"
string "FELIZ"
string "CRISE"
string "PUXAR"
string "COFRE"
string "PRACA"
string "TEMPO"
string "OPCAO"
string "CRIME"
string "APITO"
string "VERME"
string "EXAME"
string "CISNE"
string "GUETO"
string "TUTOR"
string "COROA"
string "BARCO"
string "MORAR"
string "LAVAR"
string "SABAO"
string "BATER"
string "GOSTO"
string "MORTE"
string "LIMAO"
string "NAVIO"
string "DOIDO"
string "POCAO"
string "RUINA"
string "ATUAR"
string "COURO"
string "RAPAZ"
string "LICAO"
string "BANCO"
string "GENRO"
string "PIANO"
string "EXATO"
string "HUMOR"
string "ORDEM"
string "FLUIR"
string "LEVAR"
string "GRATO"
string "PUNHO"
string "FALSO"
string "GORDO"
string "CURSO"
string "FATOR"
string "FESTA"
string "IGUAL"
string "FICAR"
string "RAMPA"
string "CANAL"
string "MILHO"
string "LIDER"
string "CHAVE"
string "ODIAR"
string "MENOR"
string "FORMA"
string "RURAL"
string "CITAR"
string "ORFAO"
string "MATAR"
string "BEBER"
string "TURNO"
string "CASAL"
string "OUVIR"
string "BRAVO"
string "DUELO"
string "MIDIA"
string "BREVE"
string "RACAO"
string "ROLAR"
string "ABRIR"
string "LETAL"
string "NOBRE"
string "GREVE"
string "PERDA"
string "NARIZ"
string "GEMEO"
string "CINCO"
string "RIVAL"
string "SUAVE"
string "IMPOR"
string "SERIE"
string "JEITO"
string "SUBIR"
string "TENSO"
string "VISAO"
string "COCAR"
string "CEDER"
string "CORAL"
string "VOCAL"
string "SENSO"
string "CLIPE"
string "PODRE"
string "CIRCO"
string "AVEIA"
string "SELAR"
string "CIVIL"
string "FILME"
string "OESTE"
string "IDOLO"
string "CORPO"
string "CERVO"
string "BERCO"
string "BOTAO"
string "ASILO"
string "BRIGA"
string "FINAL"
string "FUMAR"
string "COLAR"
string "SUGAR"
string "DIABO"
string "AFETO"
string "TENIS"
string "FEDOR"
string "GERAL"
string "PLACA"
string "LUGAR"
string "FUGIR"
string "RODAR"
string "PUDIM"
string "LAGOA"
string "PODER"
string "VERDE"
string "SUJAR"
string "VIRUS"
string "EXITO"
string "CRIAR"
string "PAPEL"
string "CHEIO"
string "ASTRO"
string "JARRO"
string "APELO"
string "CONTO"
string "VICIO"
string "CHATO"
string "CRUEL"
string "NOTAR"
string "JAULA"
string "FOCAR"
string "SABER"
string "NACAO"
string "SALAO"
string "MANHA"
string "ONTEM"
string "CICLO"
string "OLHAR"
string "GIRAR"
string "LABIO"
string "PRECO"
string "NUVEM"
string "VODCA"
string "VALER"
string "CULTO"
string "CALDO"
string "FRACO"
string "ELITE"
string "AVIAO"
string "FRASE"
string "FACIL"
string "BALSA"
string "DIETA"
string "NATAL"
string "DETER"
string "COSMO"
string "DELTA"
string "CAMPO"
string "TURCO"
string "PILAR"
string "CABRA"
string "ASSAR"
string "DIZER"
string "CAPAZ"
string "IMUNE"
string "SAUNA"
string "MADRE"
string "QUASE"
string "LIVRE"
string "PRETO"
string "NIVEL"
string "BALAO"
string "COMER"
string "FRUTO"
string "GESTO"
string "JURAR"
string "AGORA"
string "VIVER"
string "CLARO"
string "VELOZ"
string "MONTE"
string "MOEDA"
string "BANHO"
string "UNICO"
string "GANHO"
string "SUECO"
string "CHUVA"
string "ERRAR"
string "PARAR"
string "MANIA"
string "MOLDE"
string "GRACA"
string "IDEAL"
string "POMBO"
string "LUCRO"
string "SOCIO"
string "EPICO"
string "BRUTO"
string "MASSA"
string "OBVIO"
string "GENTE"
string "ANUAL"
string "PENTE"
string "DRAMA"
string "NOCAO"
string "DEUSA"
string "JUNHO"
string "CENTO"
string "FIRME"
string "RADIO"
string "MEDIO"
string "LENTO"
string "BAMBU"
string "NERVO"
string "FARSA"
string "MISSA"
string "FUNDO"
string "PEGAR"
string "FAVOR"
string "ACASO"
string "VINTE"
string "BRACO"
string "NEGAR"
string "ORGAO"
string "ARAME"
string "FREIO"
string "METRO"
string "ICONE"
string "ATOMO"
string "MEXER"
string "BICHO"
string "DURAR"
string "LENCO"
string "DEDAO"
string "TEMER"
string "MONGE"
string "GERAR"
string "GUIAR"
string "REZAR"
string "NORMA"
string "BATOM"
string "SINAL"
string "VIRAR"
string "FERIR"
string "CABER"
string "DOLAR"
string "ARROZ"
string "TEMOR"
string "GRADE"
string "FIXAR"
string "ETAPA"
string "BLUSA"
string "SACAR"
string "PERTO"
string "LOCAL"
string "VAZAR"
string "VIRAL"
string "EXPOR"
string "ANIMO"
string "POEMA"
string "SODIO"
string "TERMO"
string "DIGNO"
string "MELAO"
string "FONTE"
string "SUMIR"
string "MOCAO"
string "MIRAR"
string "USUAL"
string "POLAR"
string "TRENO"
string "RADAR"
string "CONDE"
string "JOGAR"
string "ALUNO"
string "AGUIA"
string "BARAO"
string "ATUAL"
string "FORTE"
string "DUPLO"
string "SELVA"
string "CURTO"
string "CLIMA"
string "PUNIR"
string "MUNDO"
string "PIZZA"
string "FATAL"
string "NAVAL"
string "CREDO"
string "MAGRO"
string "HOTEL"
string "SETOR"
string "LITRO"
string "PRATO"
string "OPERA"
string "DUQUE"
string "TOMAR"
string "TRIBO"
string "ARMAR"
string "VELHO"
string "ALTAR"
string "COVIL"
string "MEDIR"
string "UNIAO"
string "TABUA"
string "METAL"
string "COPIA"
string "CALOR"
string "OMBRO"
string "HEROI"
string "MOTOR"
string "SEXTO"
string "FEIXE"
string "FAROL"
string "BUQUE"
string "MEIGO"
string "NOITE"
string "ROCHA"
string "MUDAR"
string "ESQUI"
string "GOLPE"
string "PEDIR"
string "TIRAR"
string "SUITE"
string "FAZER"
string "DEVER"
string "SABOR"
string "AUTOR"
string "GLOBO"
string "FOGAO"
string "JUIZO"
string "MOVEL"
string "CORVO"
string "LATIM"
string "PLENO"
string "CAVAR"
string "BALDE"
string "RUMOR"
string "CURAR"
string "TUMOR"
string "GREGO"
string "CAUDA"
string "SOCAR"
string "TOTAL"
string "TORTO"
string "ACHAR"
string "PRECE"
string "MIUDO"
string "ARABE"
string "TEXTO"
string "LOCAO"
string "DUZIA"
string "MOVER"
string "CASAR"

; ---- Dicionario: 3266 palavras aceitas como tentativa (ordem alfabetica) ----
Dicionario :
string "ABADE"
string "ABALA"
string "ABALO"
string "ABANA"
string "ABATE"
string "ABRAM"
string "ABREM"
string "ABRIA"
string "ABRIL"
string "ABRIR"
string "ABRIU"
string "ABUSA"
string "ABUSE"
string "ABUSO"
string "ACABA"
string "ACABE"
string "ACABO"
string "ACASO"
string "ACENA"
string "ACENE"
string "ACENO"
string "ACESA"
string "ACESO"
string "ACHAM"
string "ACHAR"
string "ACHAS"
string "ACHEI"
string "ACHEM"
string "ACHOU"
string "ACIDA"
string "ACIDO"
string "ACIMA"
string "ACOES"
string "ACOLA"
string "ACRES"
string "ACUSA"
string "ACUSE"
string "ACUSO"
string "ADAGA"
string "ADAMA"
string "ADEGA"
string "ADELA"
string "ADELE"
string "ADEUS"
string "ADIAR"
string "ADIDO"
string "ADIEI"
string "ADIOU"
string "ADORA"
string "ADORE"
string "ADORO"
string "ADOTA"
string "ADOTE"
string "ADUBO"
string "AEREA"
string "AEREO"
string "AFEGA"
string "AFETA"
string "AFETE"
string "AFETO"
string "AFIAR"
string "AFINS"
string "AFOGA"
string "AFORA"
string "AGATA"
string "AGEIS"
string "AGIAM"
string "AGIDO"
string "AGIRA"
string "AGITA"
string "AGITE"
string "AGITO"
string "AGNES"
string "AGORA"
string "AGUAS"
string "AGUDA"
string "AGUDO"
string "AGUIA"
string "AINDA"
string "AIRES"
string "AJUDA"
string "AJUDE"
string "AJUDO"
string "ALADO"
string "ALAMO"
string "ALANA"
string "ALBUM"
string "ALCAS"
string "ALCES"
string "ALEGA"
string "ALEMA"
string "ALFAS"
string "ALGAS"
string "ALGUM"
string "ALIAR"
string "ALIAS"
string "ALIBI"
string "ALIOU"
string "ALISA"
string "ALISE"
string "ALMAS"
string "ALPES"
string "ALTAR"
string "ALTAS"
string "ALTER"
string "ALTOS"
string "ALUGA"
string "ALUGO"
string "ALUNA"
string "ALUNO"
string "ALVOS"
string "AMADA"
string "AMADO"
string "AMAGO"
string "AMANE"
string "AMARA"
string "AMARO"
string "AMATO"
string "AMAVA"
string "AMBAR"
string "AMBAS"
string "AMBOS"
string "AMEBA"
string "AMENO"
string "AMIDO"
string "AMIGA"
string "AMIGO"
string "AMINA"
string "AMOLE"
string "AMORA"
string "AMORE"
string "AMPLA"
string "AMPLO"
string "ANAIS"
string "ANATA"
string "ANCIA"
string "ANDAM"
string "ANDAR"
string "ANDAS"
string "ANDEI"
string "ANDEM"
string "ANDES"
string "ANDOU"
string "ANEIS"
string "ANEXO"
string "ANGEL"
string "ANGUS"
string "ANIMA"
string "ANIME"
string "ANIMO"
string "ANITA"
string "ANJOS"
string "ANOES"
string "ANOTA"
string "ANOTE"
string "ANOTO"
string "ANSIA"
string "ANTES"
string "ANTRO"
string "ANUAL"
string "ANULA"
string "ANULE"
string "ANZOL"
string "AONDE"
string "AORTA"
string "APAGA"
string "APAGO"
string "APEGA"
string "APEGO"
string "APELA"
string "APELO"
string "APENA"
string "APICE"
string "APITA"
string "APITO"
string "APOIA"
string "APOIE"
string "APOIO"
string "APOLO"
string "APTOS"
string "APURO"
string "AQUEM"
string "ARABE"
string "ARADO"
string "ARAME"
string "ARARA"
string "ARCAR"
string "ARCOS"
string "ARDEM"
string "ARDER"
string "ARDEU"
string "ARDIA"
string "ARDIL"
string "ARDOR"
string "ARDUA"
string "ARDUO"
string "AREAS"
string "AREIA"
string "ARENA"
string "ARGEL"
string "ARGOS"
string "ARIDA"
string "ARIDO"
string "ARMAR"
string "ARMAS"
string "ARMEI"
string "ARMOU"
string "AROMA"
string "ARPAO"
string "ARROZ"
string "ARTES"
string "ASILO"
string "ASPAS"
string "ASSAR"
string "ASSEI"
string "ASSIM"
string "ASSOU"
string "ASTRA"
string "ASTRO"
string "ATACA"
string "ATACO"
string "ATADA"
string "ATADO"
string "ATEAR"
string "ATEOU"
string "ATEUS"
string "ATILA"
string "ATIRA"
string "ATIRE"
string "ATIRO"
string "ATIVA"
string "ATIVE"
string "ATIVO"
string "ATLAS"
string "ATOMO"
string "ATRAI"
string "ATRAS"
string "ATRIO"
string "ATRIZ"
string "ATROZ"
string "ATUAL"
string "ATUAM"
string "ATUAR"
string "ATUEI"
string "ATUOU"
string "AUDAZ"
string "AUDIO"
string "AULAS"
string "AUTOR"
string "AUTOS"
string "AVEIA"
string "AVELA"
string "AVIAO"
string "AVIDO"
string "AVISA"
string "AVISE"
string "AVISO"
string "AXILA"
string "AZEDA"
string "AZEDO"
string "AZUIS"
string "BABAR"
string "BABAS"
string "BABEL"
string "BABOU"
string "BACIA"
string "BACON"
string "BAGAS"
string "BAGOS"
string "BAGRE"
string "BAILE"
string "BAITA"
string "BAIXA"
string "BAIXE"
string "BAIXO"
string "BALAO"
string "BALAS"
string "BALDE"
string "BALSA"
string "BAMBA"
string "BAMBU"
string "BANAL"
string "BANCA"
string "BANCO"
string "BANDA"
string "BANDO"
string "BANHA"
string "BANHO"
string "BANIR"
string "BANIU"
string "BANJO"
string "BAQUE"
string "BARAO"
string "BARBA"
string "BARCA"
string "BARCO"
string "BARDO"
string "BARES"
string "BARRA"
string "BARRO"
string "BASCO"
string "BASES"
string "BASTA"
string "BASTE"
string "BATAM"
string "BATEM"
string "BATER"
string "BATES"
string "BATEU"
string "BATIA"
string "BATOM"
string "BAZAR"
string "BEATA"
string "BEBAM"
string "BEBEM"
string "BEBER"
string "BEBES"
string "BEBEU"
string "BEBIA"
string "BEBUM"
string "BECOS"
string "BEGUM"
string "BEIJA"
string "BEIJE"
string "BEIJO"
string "BEIRA"
string "BELAS"
string "BELEM"
string "BELGA"
string "BELOS"
string "BEMOL"
string "BENTA"
string "BENTO"
string "BERCO"
string "BERNA"
string "BERRA"
string "BERRO"
string "BERTA"
string "BESTA"
string "BICHA"
string "BICHO"
string "BICOS"
string "BIFES"
string "BINGO"
string "BIPAR"
string "BIPOU"
string "BIRRA"
string "BISAO"
string "BISPO"
string "BLEFE"
string "BLITZ"
string "BLOCO"
string "BLOGS"
string "BLUES"
string "BLUSA"
string "BOATE"
string "BOATO"
string "BOBAO"
string "BOBAS"
string "BOBOS"
string "BOCAL"
string "BOCAO"
string "BOCAS"
string "BODAS"
string "BODES"
string "BOIAR"
string "BOINA"
string "BOLAO"
string "BOLAR"
string "BOLAS"
string "BOLEI"
string "BOLHA"
string "BOLOR"
string "BOLOS"
string "BOLOU"
string "BOLSA"
string "BOLSO"
string "BOMBA"
string "BONDE"
string "BONES"
string "BONGO"
string "BONUS"
string "BORDA"
string "BORDO"
string "BORIS"
string "BORRA"
string "BOSON"
string "BOSSA"
string "BOSTA"
string "BOTAM"
string "BOTAO"
string "BOTAR"
string "BOTAS"
string "BOTEI"
string "BOTEM"
string "BOTES"
string "BOTOU"
string "BOXES"
string "BRABA"
string "BRABO"
string "BRACO"
string "BRAGA"
string "BRASA"
string "BRAVA"
string "BRAVE"
string "BRAVO"
string "BREAK"
string "BREGA"
string "BREJO"
string "BREVE"
string "BRIGA"
string "BRIGO"
string "BRISA"
string "BRITO"
string "BROCA"
string "BROTA"
string "BROTO"
string "BRUMA"
string "BRUNA"
string "BRUNO"
string "BRUTA"
string "BRUTO"
string "BRUXA"
string "BRUXO"
string "BUCAL"
string "BUCHA"
string "BUFAO"
string "BUNDA"
string "BUNGA"
string "BUQUE"
string "BURRA"
string "BURRO"
string "BUSCA"
string "BUSCO"
string "BUSTO"
string "CABAL"
string "CABEM"
string "CABER"
string "CABIA"
string "CABLE"
string "CABOS"
string "CABRA"
string "CACAM"
string "CACAR"
string "CACAS"
string "CACAU"
string "CACEI"
string "CACHE"
string "CACHO"
string "CACOS"
string "CACOU"
string "CACTO"
string "CAFES"
string "CAGAM"
string "CAGAO"
string "CAGAR"
string "CAGOU"
string "CAGUE"
string "CAIAM"
string "CAIBA"
string "CAIDA"
string "CAIDO"
string "CAIRA"
string "CAIRO"
string "CAIXA"
string "CALAM"
string "CALAR"
string "CALCA"
string "CALCE"
string "CALCO"
string "CALDA"
string "CALDO"
string "CALEM"
string "CALHA"
string "CALMA"
string "CALMO"
string "CALOR"
string "CALOS"
string "CALOU"
string "CALUM"
string "CALVO"
string "CAMAS"
string "CAMPO"
string "CANAL"
string "CANIL"
string "CANJA"
string "CANOA"
string "CANOS"
string "CANSA"
string "CANSE"
string "CANSO"
string "CANTA"
string "CANTE"
string "CANTO"
string "CAPAS"
string "CAPAZ"
string "CAPIM"
string "CAPTA"
string "CAPUA"
string "CAPUZ"
string "CAQUI"
string "CARAS"
string "CARGA"
string "CARGO"
string "CARIE"
string "CARIL"
string "CARMA"
string "CARNE"
string "CAROS"
string "CARPA"
string "CARPE"
string "CARRO"
string "CARTA"
string "CASAL"
string "CASAM"
string "CASAR"
string "CASAS"
string "CASCA"
string "CASCO"
string "CASEI"
string "CASEM"
string "CASOS"
string "CASOU"
string "CASPA"
string "CASTA"
string "CATAR"
string "CATES"
string "CAUDA"
string "CAULE"
string "CAUSA"
string "CAUSE"
string "CAUSO"
string "CAVAM"
string "CAVAR"
string "CAVEI"
string "CAVEM"
string "CAVOU"
string "CEDER"
string "CEDEU"
string "CEDRO"
string "CEGAR"
string "CEGAS"
string "CEGOS"
string "CEGOU"
string "CELAS"
string "CELSO"
string "CELTA"
string "CENAS"
string "CENSO"
string "CENTO"
string "CERCA"
string "CERCO"
string "CERES"
string "CERNE"
string "CERTA"
string "CERTO"
string "CERVO"
string "CESAR"
string "CESIO"
string "CESTA"
string "CESTO"
string "CETIM"
string "CETRO"
string "CHACO"
string "CHALE"
string "CHAMA"
string "CHAME"
string "CHAMO"
string "CHAPA"
string "CHAPO"
string "CHARO"
string "CHATA"
string "CHATO"
string "CHAVE"
string "CHECA"
string "CHECO"
string "CHEFA"
string "CHEFE"
string "CHEGA"
string "CHEGO"
string "CHEIA"
string "CHEIO"
string "CHIAR"
string "CHIBA"
string "CHICA"
string "CHICO"
string "CHILE"
string "CHILI"
string "CHINA"
string "CHINO"
string "CHIPS"
string "CHITA"
string "CHOCA"
string "CHOCO"
string "CHOLO"
string "CHOPE"
string "CHORA"
string "CHORE"
string "CHORO"
string "CHOVA"
string "CHOVE"
string "CHULE"
string "CHULO"
string "CHUPA"
string "CHUPE"
string "CHUPO"
string "CHUTA"
string "CHUTE"
string "CHUTO"
string "CHUVA"
string "CICLO"
string "CIDRA"
string "CIFRA"
string "CILIO"
string "CINCO"
string "CINDI"
string "CINTA"
string "CINTO"
string "CINZA"
string "CIRCO"
string "CISCO"
string "CISNE"
string "CISTO"
string "CITAR"
string "CITEI"
string "CITOU"
string "CIUME"
string "CIVIL"
string "CIVIS"
string "CLAMA"
string "CLARA"
string "CLARO"
string "CLAUS"
string "CLAVA"
string "CLAVE"
string "CLEAR"
string "CLERO"
string "CLICA"
string "CLIMA"
string "CLINE"
string "CLIPE"
string "CLIPS"
string "CLIVE"
string "CLONE"
string "CLORO"
string "CLUBE"
string "COALA"
string "COBRA"
string "COBRE"
string "COBRI"
string "COBRO"
string "COCAR"
string "COCAS"
string "COCHE"
string "COCOA"
string "COCOS"
string "COFRE"
string "COICE"
string "COISA"
string "COITO"
string "COLAR"
string "COLEI"
string "COLES"
string "COLHA"
string "COLHE"
string "COLHI"
string "COLON"
string "COLOR"
string "COLOU"
string "COMAM"
string "COMAS"
string "COMBO"
string "COMEM"
string "COMER"
string "COMES"
string "COMEU"
string "COMIA"
string "COMUM"
string "CONDE"
string "CONES"
string "CONGA"
string "CONGO"
string "CONTA"
string "CONTE"
string "CONTO"
string "COPAS"
string "COPIA"
string "COPIE"
string "COPOS"
string "COQUE"
string "CORAL"
string "CORAO"
string "CORAR"
string "CORCA"
string "CORDA"
string "CORES"
string "CORJA"
string "CORNO"
string "COROA"
string "CORPO"
string "CORRA"
string "CORRE"
string "CORRI"
string "CORRO"
string "CORSO"
string "CORTA"
string "CORTE"
string "CORTO"
string "CORVO"
string "COSMO"
string "COSPE"
string "COSTA"
string "COTAS"
string "COUBE"
string "COURO"
string "COUVE"
string "COVAS"
string "COVIL"
string "COXAS"
string "CRACK"
string "CRAVO"
string "CREDO"
string "CREEM"
string "CREIA"
string "CREIO"
string "CREME"
string "CREPE"
string "CRETA"
string "CRIAM"
string "CRIAR"
string "CRIAS"
string "CRIEI"
string "CRIEM"
string "CRIME"
string "CRINA"
string "CRIOU"
string "CRISE"
string "CROMO"
string "CRUAS"
string "CRUEL"
string "CRUZA"
string "CRUZE"
string "CRUZO"
string "CUBOS"
string "CUBRA"
string "CUBRO"
string "CUECA"
string "CUIDA"
string "CUIDE"
string "CUIDO"
string "CUJAS"
string "CUJOS"
string "CULPA"
string "CULPE"
string "CULPO"
string "CULTA"
string "CULTO"
string "CUMES"
string "CUNHA"
string "CUPIM"
string "CUPOM"
string "CURAM"
string "CURAR"
string "CURAS"
string "CURDO"
string "CUREI"
string "CURIE"
string "CUROU"
string "CURRY"
string "CURSO"
string "CURTA"
string "CURTE"
string "CURTI"
string "CURTO"
string "CURVA"
string "CURVE"
string "CURVO"
string "CUSPA"
string "CUSPE"
string "CUSPI"
string "CUSPO"
string "CUSTA"
string "CUSTE"
string "CUSTO"
string "DADAS"
string "DADOS"
string "DALAI"
string "DALIA"
string "DAMAS"
string "DAMOS"
string "DANAR"
string "DANCA"
string "DANCE"
string "DANCO"
string "DANDO"
string "DANEM"
string "DANES"
string "DANOS"
string "DANTE"
string "DAQUI"
string "DARAO"
string "DARDO"
string "DAREI"
string "DAREM"
string "DARIA"
string "DATAM"
string "DATAS"
string "DAVAM"
string "DEBIL"
string "DEDAL"
string "DEDAO"
string "DEDOS"
string "DEITA"
string "DEITE"
string "DEITO"
string "DEIXA"
string "DEIXE"
string "DEIXO"
string "DELAS"
string "DELES"
string "DELIA"
string "DELTA"
string "DEMBE"
string "DEMOS"
string "DENSA"
string "DENSO"
string "DENTE"
string "DEPOR"
string "DEPOS"
string "DERAM"
string "DEREM"
string "DESAI"
string "DESCA"
string "DESCE"
string "DESCI"
string "DESCO"
string "DESDE"
string "DESSA"
string "DESSE"
string "DESTA"
string "DESTE"
string "DETEM"
string "DETER"
string "DEUSA"
string "DEVAM"
string "DEVEM"
string "DEVER"
string "DEVES"
string "DEVEU"
string "DEVIA"
string "DIABA"
string "DIABO"
string "DIANA"
string "DICAS"
string "DIETA"
string "DIGAM"
string "DIGAS"
string "DIGNA"
string "DIGNO"
string "DIMAS"
string "DINGO"
string "DIQUE"
string "DIRAO"
string "DIREI"
string "DIRIA"
string "DISCO"
string "DISSE"
string "DISSO"
string "DISTO"
string "DITAR"
string "DITAS"
string "DITOS"
string "DIVAS"
string "DIZEM"
string "DIZER"
string "DIZES"
string "DIZIA"
string "DOADO"
string "DOBRA"
string "DOBRE"
string "DOBRO"
string "DOCAS"
string "DOCES"
string "DOCIL"
string "DOGMA"
string "DOIDA"
string "DOIDO"
string "DOLAR"
string "DOLCE"
string "DOMAR"
string "DONAS"
string "DONDE"
string "DONOS"
string "DORES"
string "DORME"
string "DORMI"
string "DORSO"
string "DOSES"
string "DOTES"
string "DRAGO"
string "DRAMA"
string "DRENA"
string "DRENO"
string "DRIVE"
string "DROGA"
string "DROGO"
string "DUBLE"
string "DUCHA"
string "DUCHE"
string "DUELO"
string "DUETO"
string "DUMAS"
string "DUMBO"
string "DUNAS"
string "DUPLA"
string "DUPLO"
string "DUQUE"
string "DURAM"
string "DURAO"
string "DURAR"
string "DURAS"
string "DURMA"
string "DURMO"
string "DUROS"
string "DUROU"
string "DUTOS"
string "DUZIA"
string "EBANO"
string "EBOLA"
string "ECOAM"
string "EDEMA"
string "EDIPO"
string "EGUAS"
string "EIXOS"
string "ELEVA"
string "ELEVE"
string "ELFOS"
string "ELINA"
string "ELITE"
string "EMANA"
string "EMITA"
string "EMITE"
string "ENCHA"
string "ENCHE"
string "ENCHI"
string "ENCHO"
string "ENEMA"
string "ENFIA"
string "ENFIE"
string "ENFIM"
string "ENFIO"
string "ENJOA"
string "ENJOO"
string "ENOJA"
string "ENTAO"
string "ENTER"
string "ENTES"
string "ENTRA"
string "ENTRE"
string "ENTRO"
string "ENVIA"
string "ENVIE"
string "ENVIO"
string "EPICA"
string "EPICO"
string "EPOCA"
string "ERETA"
string "ERETO"
string "ERGAM"
string "ERGUE"
string "ERGUI"
string "ERICA"
string "ERRAM"
string "ERRAR"
string "ERREI"
string "ERROS"
string "ERROU"
string "ERVAS"
string "ESPIA"
string "ESPIE"
string "ESQUI"
string "ESSAS"
string "ESSES"
string "ESTAO"
string "ESTAR"
string "ESTAS"
string "ESTES"
string "ESTOU"
string "ETAPA"
string "ETICA"
string "ETICO"
string "ETNIA"
string "EUROS"
string "EVITA"
string "EVITE"
string "EVITO"
string "EVOCA"
string "EXALA"
string "EXAME"
string "EXATA"
string "EXATO"
string "EXIBE"
string "EXIGE"
string "EXIGI"
string "EXIJA"
string "EXIJO"
string "EXITO"
string "EXODO"
string "EXPOE"
string "EXPOR"
string "EXPOS"
string "EXPUS"
string "EXTRA"
string "FACAM"
string "FACAO"
string "FACAS"
string "FACES"
string "FACIL"
string "FACTO"
string "FADAS"
string "FAIXA"
string "FALAM"
string "FALAR"
string "FALAS"
string "FALCO"
string "FALEI"
string "FALEM"
string "FALES"
string "FALHA"
string "FALHE"
string "FALHO"
string "FALIR"
string "FALIU"
string "FALOU"
string "FALSA"
string "FALSO"
string "FALTA"
string "FALTE"
string "FARAO"
string "FARAS"
string "FARDA"
string "FARDO"
string "FAREI"
string "FARIA"
string "FARIS"
string "FAROL"
string "FARPA"
string "FARRA"
string "FARSA"
string "FARTA"
string "FARTO"
string "FASES"
string "FATAL"
string "FATIA"
string "FATOR"
string "FATOS"
string "FAUNA"
string "FAVOR"
string "FAZEI"
string "FAZEM"
string "FAZER"
string "FAZES"
string "FAZIA"
string "FEBRE"
string "FECAL"
string "FECHA"
string "FECHE"
string "FECHO"
string "FEDEM"
string "FEDER"
string "FEDIA"
string "FEDOR"
string "FEIAS"
string "FEIOS"
string "FEIRA"
string "FEITA"
string "FEITO"
string "FEIXE"
string "FELIZ"
string "FEMEA"
string "FEMUR"
string "FENDA"
string "FENIX"
string "FERAS"
string "FEREM"
string "FERIR"
string "FERIU"
string "FEROZ"
string "FERRA"
string "FERRE"
string "FERRO"
string "FERVA"
string "FERVE"
string "FESTA"
string "FETAL"
string "FETOS"
string "FEUDO"
string "FEZES"
string "FIADA"
string "FIADO"
string "FIBRA"
string "FICAM"
string "FICAR"
string "FICAS"
string "FICHA"
string "FICOU"
string "FIEIS"
string "FIGOS"
string "FILAO"
string "FILAS"
string "FILES"
string "FILHA"
string "FILHO"
string "FILMA"
string "FILME"
string "FILMO"
string "FINAL"
string "FINAS"
string "FINGE"
string "FINGI"
string "FINJA"
string "FINJO"
string "FINOS"
string "FIQUE"
string "FIRMA"
string "FIRME"
string "FITAS"
string "FIXAR"
string "FIXAS"
string "FIXEI"
string "FIXOS"
string "FIXOU"
string "FIZER"
string "FLACO"
string "FLAME"
string "FLASH"
string "FLOCO"
string "FLORA"
string "FLUEM"
string "FLUIR"
string "FLUIU"
string "FLUOR"
string "FLUXO"
string "FOBIA"
string "FOCAL"
string "FOCAR"
string "FOCAS"
string "FOCOS"
string "FOCOU"
string "FOCUS"
string "FODAM"
string "FODAS"
string "FODEM"
string "FODER"
string "FODEU"
string "FOFAS"
string "FOFOS"
string "FOGAO"
string "FOGEM"
string "FOGOS"
string "FOICE"
string "FOLGA"
string "FOLHA"
string "FOMOS"
string "FONES"
string "FONTE"
string "FOQUE"
string "FORAM"
string "FORAS"
string "FORCA"
string "FORCE"
string "FORCO"
string "FOREM"
string "FORES"
string "FORJA"
string "FORMA"
string "FORME"
string "FORNO"
string "FORRO"
string "FORTE"
string "FORUM"
string "FOSSA"
string "FOSSE"
string "FOSSO"
string "FOSTE"
string "FOTON"
string "FOTOS"
string "FRACA"
string "FRACO"
string "FRADE"
string "FRASE"
string "FREAR"
string "FREIA"
string "FREIE"
string "FREIO"
string "FRETE"
string "FRIAS"
string "FRIOS"
string "FRITA"
string "FRITE"
string "FRITO"
string "FROTA"
string "FRUTA"
string "FRUTO"
string "FUCAR"
string "FUGAS"
string "FUGAZ"
string "FUGIA"
string "FUGIR"
string "FUGIU"
string "FUJAM"
string "FUJAO"
string "FUMAM"
string "FUMAR"
string "FUMEI"
string "FUMEM"
string "FUMOU"
string "FUNDA"
string "FUNDE"
string "FUNDO"
string "FUNGO"
string "FUNIL"
string "FURAO"
string "FURAR"
string "FUREI"
string "FURIA"
string "FUROR"
string "FUROS"
string "FUROU"
string "FURTO"
string "FUSAO"
string "FUSCA"
string "FUSCO"
string "FUTIL"
string "FUZIL"
string "FUZIS"
string "GABAR"
string "GABOU"
string "GAETA"
string "GAITA"
string "GAJOS"
string "GALAO"
string "GALES"
string "GALHO"
string "GALIA"
string "GALOS"
string "GALRA"
string "GAMAO"
string "GAMBA"
string "GAMES"
string "GANGA"
string "GANHA"
string "GANHE"
string "GANHO"
string "GANSO"
string "GARBO"
string "GARCA"
string "GARFO"
string "GARRA"
string "GASES"
string "GASTA"
string "GASTE"
string "GASTO"
string "GATAO"
string "GATAS"
string "GATES"
string "GATOS"
string "GAUSS"
string "GAZES"
string "GEADA"
string "GELAR"
string "GEMAS"
string "GEMEA"
string "GEMEO"
string "GEMER"
string "GENES"
string "GENIO"
string "GENRO"
string "GENTE"
string "GERAL"
string "GERAM"
string "GERAR"
string "GERIR"
string "GERME"
string "GEROU"
string "GESSO"
string "GESTO"
string "GIBIS"
string "GINGA"
string "GIRAM"
string "GIRAR"
string "GIREM"
string "GIRIA"
string "GIROS"
string "GIROU"
string "GLACE"
string "GLOBO"
string "GNOMO"
string "GOELA"
string "GOLEM"
string "GOLES"
string "GOLFE"
string "GOLFO"
string "GOLPE"
string "GOMES"
string "GONGO"
string "GONZO"
string "GORDA"
string "GORDO"
string "GORRO"
string "GOSMA"
string "GOSTA"
string "GOSTE"
string "GOSTO"
string "GOTAS"
string "GOUDA"
string "GOZAM"
string "GOZAR"
string "GOZEI"
string "GOZOU"
string "GRAAL"
string "GRACA"
string "GRADE"
string "GRADO"
string "GRAMA"
string "GRANA"
string "GRAOS"
string "GRATA"
string "GRATO"
string "GRAUS"
string "GRAVA"
string "GRAVE"
string "GRAVO"
string "GRAXA"
string "GRECO"
string "GREGA"
string "GREGO"
string "GRETA"
string "GREVE"
string "GRIFE"
string "GRIFO"
string "GRILO"
string "GRIPE"
string "GRITA"
string "GRITE"
string "GRITO"
string "GRUDA"
string "GRUDE"
string "GRUPO"
string "GRUTA"
string "GUAPO"
string "GUETO"
string "GUIAM"
string "GUIAO"
string "GUIAR"
string "GUIAS"
string "GUIDE"
string "GUIDO"
string "GUINE"
string "GUIOU"
string "GUISE"
string "GUMBO"
string "GUMES"
string "GURIA"
string "HABIL"
string "HADJI"
string "HAJAM"
string "HARAS"
string "HAREM"
string "HARPA"
string "HASTA"
string "HASTE"
string "HAVER"
string "HAVIA"
string "HELIO"
string "HENRY"
string "HERDA"
string "HEROI"
string "HERTZ"
string "HIDRA"
string "HIENA"
string "HIMEN"
string "HINDI"
string "HINDU"
string "HINES"
string "HINOS"
string "HIPER"
string "HOBBY"
string "HOMEM"
string "HONOR"
string "HONRA"
string "HONRE"
string "HONRO"
string "HORAS"
string "HORDA"
string "HORTA"
string "HOTEL"
string "HOUVE"
string "HUMOR"
string "HUNOS"
string "HURRA"
string "IAMOS"
string "IAQUE"
string "IATES"
string "IBOPE"
string "ICARO"
string "ICONE"
string "IDADE"
string "IDEAL"
string "IDEIA"
string "IDOLO"
string "IDOSA"
string "IDOSO"
string "IENES"
string "IGUAL"
string "ILESA"
string "ILESO"
string "ILHAS"
string "ILUDA"
string "IMITA"
string "IMITE"
string "IMPAR"
string "IMPOE"
string "IMPOR"
string "IMPOS"
string "IMUNE"
string "INALA"
string "INATA"
string "INATO"
string "INCAS"
string "INCHA"
string "INDIA"
string "INDIO"
string "INDUZ"
string "INTER"
string "INVES"
string "IRADA"
string "IRADO"
string "IRENA"
string "IRENE"
string "IRIAM"
string "IRIAS"
string "IRINA"
string "IRISA"
string "IRMAO"
string "IRMAS"
string "IRMOS"
string "ISCAS"
string "ISOLA"
string "ISOLE"
string "ITACA"
string "ITENS"
string "JANGO"
string "JANJA"
string "JANOS"
string "JANTA"
string "JANTE"
string "JANTO"
string "JAPAO"
string "JAPAS"
string "JARDA"
string "JARRA"
string "JARRO"
string "JATOS"
string "JAULA"
string "JAZEM"
string "JEANS"
string "JEITO"
string "JEJUM"
string "JEOVA"
string "JESUS"
string "JIMBO"
string "JIPES"
string "JOANA"
string "JOGAM"
string "JOGAR"
string "JOGOS"
string "JOGOU"
string "JOGUE"
string "JOIAS"
string "JONAS"
string "JONES"
string "JONJO"
string "JORGE"
string "JORRA"
string "JOVEM"
string "JUANA"
string "JUDAS"
string "JUDEU"
string "JUDIA"
string "JUIZA"
string "JUIZO"
string "JULES"
string "JULGA"
string "JULGO"
string "JULHO"
string "JUNCO"
string "JUNHO"
string "JUNTA"
string "JUNTE"
string "JUNTO"
string "JURAM"
string "JURAR"
string "JURAS"
string "JUREI"
string "JURIS"
string "JUROS"
string "JUROU"
string "JUSTA"
string "JUSTO"
string "KHMER"
string "LABIA"
string "LABIO"
string "LACAR"
string "LACOS"
string "LACRE"
string "LADOS"
string "LADRA"
string "LAGOA"
string "LAGOS"
string "LAMBA"
string "LAMBE"
string "LAMBO"
string "LANCA"
string "LANCE"
string "LANCO"
string "LAPIS"
string "LAPSO"
string "LARES"
string "LARGA"
string "LARGO"
string "LARIS"
string "LARVA"
string "LASCA"
string "LASER"
string "LASSE"
string "LATAO"
string "LATAS"
string "LATEM"
string "LATER"
string "LATEX"
string "LATIM"
string "LATIR"
string "LAUDO"
string "LAURA"
string "LAVAM"
string "LAVAR"
string "LAVEI"
string "LAVEM"
string "LAVOU"
string "LAZER"
string "LEAIS"
string "LEBRE"
string "LEGAL"
string "LEIAM"
string "LEIGO"
string "LEILA"
string "LEITE"
string "LEITO"
string "LEMOS"
string "LENCO"
string "LENDA"
string "LENDO"
string "LENHA"
string "LENTA"
string "LENTE"
string "LENTO"
string "LEOES"
string "LEONE"
string "LEPRA"
string "LEQUE"
string "LERAM"
string "LERDA"
string "LERDO"
string "LEREI"
string "LEREM"
string "LERIA"
string "LESAO"
string "LESMA"
string "LESSE"
string "LESTE"
string "LETAL"
string "LETRA"
string "LEVAM"
string "LEVAR"
string "LEVAS"
string "LEVEI"
string "LEVEM"
string "LEVES"
string "LEVOU"
string "LHAMA"
string "LIANA"
string "LIBIA"
string "LIBRA"
string "LIBRE"
string "LICAO"
string "LICEU"
string "LICOR"
string "LIDAM"
string "LIDAR"
string "LIDAS"
string "LIDEI"
string "LIDER"
string "LIDOS"
string "LIDOU"
string "LIGAM"
string "LIGAR"
string "LIGAS"
string "LIGHT"
string "LIGIA"
string "LIGOU"
string "LIGUE"
string "LILAS"
string "LIMAO"
string "LIMBO"
string "LIMPA"
string "LIMPE"
string "LIMPO"
string "LINCE"
string "LINDA"
string "LINDO"
string "LINHA"
string "LINHO"
string "LINKS"
string "LIRAS"
string "LIRIO"
string "LISAS"
string "LISOS"
string "LISSA"
string "LISTA"
string "LITIO"
string "LITRO"
string "LIVES"
string "LIVIA"
string "LIVRA"
string "LIVRE"
string "LIVRO"
string "LIXAO"
string "LIXAR"
string "LIXOS"
string "LOBBY"
string "LOBOS"
string "LOCAL"
string "LOCAO"
string "LOGAR"
string "LOGIN"
string "LOIRA"
string "LOIRO"
string "LOJAS"
string "LOMBO"
string "LONDO"
string "LONGA"
string "LONGE"
string "LONGO"
string "LOPES"
string "LORCA"
string "LORDE"
string "LOTAR"
string "LOTES"
string "LOTUS"
string "LOUCA"
string "LOUCO"
string "LOURA"
string "LOURO"
string "LOUSA"
string "LOUVE"
string "LUANA"
string "LUCAS"
string "LUCIA"
string "LUCIO"
string "LUCRA"
string "LUCRO"
string "LUGAR"
string "LULAS"
string "LUNAR"
string "LUPUS"
string "LUTAM"
string "LUTAR"
string "LUTAS"
string "LUTEI"
string "LUTEM"
string "LUTOU"
string "LUVAS"
string "LUXOS"
string "LUZES"
string "MAARI"
string "MACAS"
string "MACAU"
string "MACHO"
string "MACIA"
string "MACIO"
string "MACOM"
string "MACOS"
string "MADRE"
string "MAFIA"
string "MAGDA"
string "MAGIA"
string "MAGMA"
string "MAGNA"
string "MAGNO"
string "MAGOA"
string "MAGOE"
string "MAGOO"
string "MAGOS"
string "MAGRA"
string "MAGRO"
string "MAHDI"
string "MAIAS"
string "MAIOR"
string "MAJOR"
string "MALAS"
string "MALES"
string "MALHA"
string "MALHO"
string "MALTA"
string "MALTE"
string "MAMAE"
string "MAMAO"
string "MAMAR"
string "MAMAS"
string "MAMBO"
string "MANCA"
string "MANCO"
string "MANDA"
string "MANDE"
string "MANDI"
string "MANDO"
string "MANES"
string "MANGA"
string "MANHA"
string "MANIA"
string "MANJA"
string "MANOS"
string "MANSA"
string "MANSO"
string "MANTA"
string "MANTO"
string "MAPAS"
string "MAPLE"
string "MARCA"
string "MARCO"
string "MARES"
string "MARGA"
string "MARGE"
string "MARGO"
string "MARIA"
string "MARIS"
string "MARRA"
string "MARTA"
string "MARTE"
string "MASSA"
string "MATAM"
string "MATAR"
string "MATAS"
string "MATEI"
string "MATEM"
string "MATOU"
string "MAURA"
string "MAURO"
string "MAXIM"
string "MECHA"
string "MEDEM"
string "MEDIA"
string "MEDIO"
string "MEDIR"
string "MEDIU"
string "MEDOS"
string "MEIAS"
string "MEIGA"
string "MEIGO"
string "MEIOS"
string "MELAO"
string "MELBA"
string "MENOR"
string "MENOS"
string "MENTA"
string "MENTE"
string "MENTI"
string "MENUS"
string "MERAS"
string "MERCE"
string "MERDA"
string "MEROS"
string "MESAS"
string "MESES"
string "MESMA"
string "MESMO"
string "METAL"
string "METAM"
string "METAS"
string "METEM"
string "METER"
string "METEU"
string "METIA"
string "METRO"
string "MEXAM"
string "MEXAS"
string "MEXEM"
string "MEXER"
string "MEXEU"
string "MEXIA"
string "MIAMI"
string "MICHA"
string "MICRO"
string "MIDAS"
string "MIDIA"
string "MIJAM"
string "MIJAO"
string "MIJAR"
string "MIJEI"
string "MIJOU"
string "MILES"
string "MILHA"
string "MILHO"
string "MILOS"
string "MIMAR"
string "MIMOS"
string "MINAR"
string "MINAS"
string "MINGO"
string "MINHA"
string "MINOR"
string "MINTA"
string "MINTO"
string "MIOJO"
string "MIOLO"
string "MIOPE"
string "MIRAI"
string "MIRAR"
string "MIREI"
string "MIREM"
string "MIRIM"
string "MIROU"
string "MIRRA"
string "MISSA"
string "MISTA"
string "MISTO"
string "MITOS"
string "MIUDA"
string "MIUDO"
string "MOCAO"
string "MOCAS"
string "MOCHA"
string "MOCOS"
string "MODAS"
string "MODEM"
string "MODOS"
string "MODUS"
string "MOEDA"
string "MOGNO"
string "MOIDA"
string "MOIDO"
string "MOIRA"
string "MOITA"
string "MOLAR"
string "MOLAS"
string "MOLDA"
string "MOLDE"
string "MOLES"
string "MOLHA"
string "MOLHE"
string "MOLHO"
string "MONDE"
string "MONDO"
string "MONGE"
string "MONGO"
string "MONTA"
string "MONTE"
string "MONTO"
string "MORAL"
string "MORAM"
string "MORAR"
string "MORDA"
string "MORDE"
string "MORDI"
string "MORDO"
string "MOREI"
string "MORNA"
string "MORNO"
string "MOROU"
string "MORRA"
string "MORRE"
string "MORRI"
string "MORRO"
string "MORSA"
string "MORSE"
string "MORTA"
string "MORTE"
string "MORTO"
string "MOSCA"
string "MOTEL"
string "MOTIM"
string "MOTOR"
string "MOTOS"
string "MOURO"
string "MOUSE"
string "MOVAM"
string "MOVEL"
string "MOVEM"
string "MOVER"
string "MOVES"
string "MOVEU"
string "MOVIA"
string "MUDAM"
string "MUDAR"
string "MUDAS"
string "MUDEI"
string "MUDEM"
string "MUDOS"
string "MUDOU"
string "MUITA"
string "MUITO"
string "MULAS"
string "MULTA"
string "MUMIA"
string "MUNDO"
string "MUNGO"
string "MURAL"
string "MUROS"
string "MURRO"
string "MUSAS"
string "MUSEU"
string "MUSGO"
string "MUTUA"
string "MUTUO"
string "NABOS"
string "NACAO"
string "NADAM"
string "NADAR"
string "NADEI"
string "NADEM"
string "NADIR"
string "NADOU"
string "NAGAR"
string "NANDO"
string "NANDU"
string "NARDO"
string "NARIZ"
string "NASAL"
string "NASCA"
string "NASCE"
string "NASCI"
string "NATAL"
string "NAVAL"
string "NAVES"
string "NAVIO"
string "NAZIS"
string "NEGAM"
string "NEGAO"
string "NEGAR"
string "NEGOU"
string "NEGRA"
string "NEGRO"
string "NEGUE"
string "NELAS"
string "NELES"
string "NENEM"
string "NEPAL"
string "NERDS"
string "NERVO"
string "NESSA"
string "NESSE"
string "NESTA"
string "NESTE"
string "NETAS"
string "NETOS"
string "NEURO"
string "NEVAR"
string "NEVES"
string "NEVOA"
string "NEVOU"
string "NICHO"
string "NINAR"
string "NINFA"
string "NINHO"
string "NINJA"
string "NISSO"
string "NISTO"
string "NITRO"
string "NIVEL"
string "NOBEL"
string "NOBRE"
string "NOCAO"
string "NOISE"
string "NOITE"
string "NOIVA"
string "NOIVO"
string "NOMES"
string "NORMA"
string "NORTE"
string "NOSSA"
string "NOSSO"
string "NOTAM"
string "NOTAR"
string "NOTAS"
string "NOTEI"
string "NOTEM"
string "NOTOU"
string "NOVAS"
string "NOVES"
string "NOVOS"
string "NOZES"
string "NUDEZ"
string "NUMAS"
string "NUNCA"
string "NUTRE"
string "NUVEM"
string "NYLON"
string "OASIS"
string "OBESA"
string "OBESO"
string "OBITO"
string "OBRAS"
string "OBTEM"
string "OBTER"
string "OBVIA"
string "OBVIO"
string "OCUPA"
string "OCUPE"
string "OCUPO"
string "ODEIA"
string "ODEIE"
string "ODEIO"
string "ODIAR"
string "ODIEI"
string "ODIOU"
string "OESTE"
string "OGIVA"
string "OGROS"
string "OLEOS"
string "OLHAI"
string "OLHAM"
string "OLHAR"
string "OLHAS"
string "OLHEI"
string "OLHEM"
string "OLHES"
string "OLHOS"
string "OLHOU"
string "OLIVA"
string "OLIVE"
string "OMAHA"
string "OMBRO"
string "OMEGA"
string "ONCAS"
string "ONDAS"
string "ONTEM"
string "OPALA"
string "OPCAO"
string "OPERA"
string "OPERE"
string "OPERO"
string "OPOEM"
string "OPTAR"
string "OPTEI"
string "OPTOU"
string "ORAIS"
string "ORCAS"
string "ORDEM"
string "ORFAO"
string "ORFAS"
string "ORGAO"
string "ORGIA"
string "OSSEA"
string "OSSEO"
string "OSSOS"
string "OSTRA"
string "OTELO"
string "OTICA"
string "OTICO"
string "OTIMA"
string "OTIMO"
string "OTONI"
string "OUCAM"
string "OUROS"
string "OUSAM"
string "OUSAR"
string "OUSEI"
string "OUSOU"
string "OUTRA"
string "OUTRO"
string "OUVEM"
string "OUVES"
string "OUVIA"
string "OUVIR"
string "OUVIU"
string "OVULO"
string "OXALA"
string "OXIDO"
string "PACAS"
string "PACTO"
string "PADMA"
string "PADRE"
string "PAGAM"
string "PAGAO"
string "PAGAR"
string "PAGAS"
string "PAGER"
string "PAGOS"
string "PAGOU"
string "PAGUE"
string "PAIRA"
string "PALCO"
string "PALHA"
string "PALMA"
string "PALMO"
string "PANCA"
string "PANDA"
string "PANOS"
string "PAPAI"
string "PAPAL"
string "PAPAO"
string "PAPAS"
string "PAPEL"
string "PAPOS"
string "PAPUA"
string "PARAM"
string "PARAR"
string "PARAS"
string "PARDO"
string "PAREI"
string "PAREM"
string "PAREO"
string "PARES"
string "PARIA"
string "PARIR"
string "PARIS"
string "PARIU"
string "PARMA"
string "PAROU"
string "PARTA"
string "PARTE"
string "PARTI"
string "PARTO"
string "PARVA"
string "PARVO"
string "PASMA"
string "PASMO"
string "PASSA"
string "PASSE"
string "PASSO"
string "PASTA"
string "PASTO"
string "PATAS"
string "PATEL"
string "PATIO"
string "PATOS"
string "PAULA"
string "PAULO"
string "PAUSA"
string "PAUSE"
string "PAUTA"
string "PAVAO"
string "PAVIO"
string "PAVOR"
string "PAZES"
string "PECAM"
string "PECAR"
string "PECAS"
string "PECOU"
string "PEDAL"
string "PEDEM"
string "PEDIA"
string "PEDIR"
string "PEDIU"
string "PEDRA"
string "PEDRO"
string "PEGAM"
string "PEGAR"
string "PEGAS"
string "PEGOS"
string "PEGOU"
string "PEGUE"
string "PEIDA"
string "PEIDO"
string "PEITO"
string "PEIXE"
string "PELAS"
string "PELES"
string "PELOS"
string "PENAL"
string "PENAS"
string "PENCE"
string "PENIS"
string "PENSA"
string "PENSE"
string "PENSO"
string "PENTE"
string "PEOES"
string "PEQUE"
string "PERAS"
string "PERCA"
string "PERCO"
string "PERDA"
string "PERDE"
string "PERDI"
string "PERLA"
string "PERNA"
string "PERSA"
string "PERTO"
string "PERUA"
string "PERUS"
string "PESAM"
string "PESAR"
string "PESCA"
string "PESCO"
string "PESOS"
string "PESOU"
string "PESTE"
string "PETRA"
string "PIADA"
string "PIANO"
string "PICAM"
string "PICAR"
string "PICHE"
string "PICOS"
string "PICOU"
string "PIFOU"
string "PILAR"
string "PILAS"
string "PILHA"
string "PINCA"
string "PINES"
string "PINGA"
string "PINGO"
string "PINHO"
string "PINOS"
string "PINTA"
string "PINTE"
string "PINTO"
string "PIORA"
string "PIORE"
string "PIPAS"
string "PIQUE"
string "PIRAR"
string "PIREI"
string "PIRES"
string "PIROU"
string "PISAM"
string "PISAR"
string "PISCA"
string "PISEI"
string "PISEM"
string "PISOS"
string "PISOU"
string "PISTA"
string "PITON"
string "PITOU"
string "PIZZA"
string "PLACA"
string "PLANA"
string "PLANO"
string "PLATO"
string "PLEBE"
string "PLENA"
string "PLENO"
string "PLUMA"
string "PLUTO"
string "PNEUS"
string "POBRE"
string "POCAO"
string "POCAS"
string "POCOS"
string "PODAR"
string "PODEM"
string "PODER"
string "PODES"
string "PODIA"
string "PODIO"
string "PODRE"
string "POEMA"
string "POETA"
string "POLAR"
string "POLCA"
string "POLEN"
string "POLIA"
string "POLIO"
string "POLIR"
string "POLOS"
string "POLPA"
string "POLVO"
string "POMAR"
string "POMBA"
string "POMBO"
string "POMOS"
string "POMPA"
string "PONCE"
string "PONDO"
string "PONEI"
string "PONGO"
string "PONHA"
string "PONHO"
string "PONTA"
string "PONTE"
string "PONTO"
string "POQUE"
string "PORAO"
string "PORCA"
string "PORCO"
string "POREI"
string "POREM"
string "PORIA"
string "PORNO"
string "POROS"
string "PORRA"
string "PORRE"
string "PORTA"
string "PORTE"
string "PORTO"
string "POSAR"
string "POSES"
string "POSOU"
string "POSSA"
string "POSSE"
string "POSSO"
string "POSTA"
string "POSTE"
string "POSTO"
string "POTES"
string "POTRO"
string "POUCA"
string "POUCO"
string "POUPA"
string "POUPE"
string "POUSA"
string "POUSE"
string "POUSO"
string "POVOS"
string "PRACA"
string "PRADO"
string "PRAGA"
string "PRAIA"
string "PRATA"
string "PRATO"
string "PRAXE"
string "PRAZO"
string "PRECE"
string "PRECO"
string "PREGA"
string "PREGO"
string "PRESA"
string "PRESO"
string "PRETA"
string "PRETO"
string "PREVE"
string "PREVI"
string "PREZA"
string "PREZE"
string "PRIMA"
string "PRIME"
string "PRIMO"
string "PRIOR"
string "PRIUS"
string "PROLE"
string "PROSA"
string "PROVA"
string "PROVE"
string "PROVO"
string "PSICO"
string "PUDER"
string "PUDIM"
string "PUDOR"
string "PULAM"
string "PULAR"
string "PULEI"
string "PULEM"
string "PULGA"
string "PULOS"
string "PULOU"
string "PULSA"
string "PULSO"
string "PUMAS"
string "PUNHA"
string "PUNHO"
string "PUNIR"
string "PUNIU"
string "PUNKS"
string "PUNTA"
string "PURAS"
string "PUROS"
string "PUSER"
string "PUTAS"
string "PUTOS"
string "PUXAM"
string "PUXAO"
string "PUXAR"
string "PUXEI"
string "PUXEM"
string "PUXOU"
string "QUAIS"
string "QUALE"
string "QUARK"
string "QUASE"
string "QUEDA"
string "QUEPE"
string "QUERO"
string "QUICA"
string "QUILO"
string "QUINA"
string "QUITE"
string "QUOTA"
string "RABOS"
string "RACAO"
string "RACAS"
string "RACHA"
string "RACHE"
string "RADAR"
string "RADIO"
string "RAIAR"
string "RAIOS"
string "RAIVA"
string "RALAR"
string "RALEI"
string "RAMAL"
string "RAMBO"
string "RAMOS"
string "RAMPA"
string "RANCE"
string "RANGE"
string "RANGO"
string "RANHO"
string "RAPAZ"
string "RAPEL"
string "RAPTO"
string "RARAS"
string "RAROS"
string "RASAS"
string "RASGA"
string "RASGO"
string "RASOS"
string "RASPA"
string "RASPE"
string "RASTA"
string "RASTO"
string "RATOS"
string "RAVES"
string "RAZAO"
string "REAGE"
string "REAGI"
string "REAIS"
string "REAJA"
string "REAJO"
string "REBEL"
string "RECAI"
string "RECEM"
string "RECUA"
string "RECUE"
string "RECUO"
string "REDEA"
string "REDES"
string "REDOR"
string "REDUZ"
string "REFEM"
string "REFEZ"
string "REFIL"
string "REFIZ"
string "REGAL"
string "REGAR"
string "REGER"
string "REGRA"
string "REGUA"
string "REINA"
string "REINO"
string "RELES"
string "RELVA"
string "REMAR"
string "REMEM"
string "REMIX"
string "REMOS"
string "RENAL"
string "RENAS"
string "RENDA"
string "RENDE"
string "RENDO"
string "REPOR"
string "RESTA"
string "RESTE"
string "RESTO"
string "RETAL"
string "RETAS"
string "RETEM"
string "RETER"
string "RETOS"
string "RETRO"
string "REUNA"
string "REUNE"
string "REUNI"
string "REVER"
string "REVES"
string "REYES"
string "REZAM"
string "REZAR"
string "REZAS"
string "REZEI"
string "REZEM"
string "REZOU"
string "RICAS"
string "RICOS"
string "RIFLE"
string "RIGOR"
string "RIMAR"
string "RIMAS"
string "RIMEL"
string "RIMOS"
string "RINDO"
string "RIRAM"
string "RIREM"
string "RIRIA"
string "RISCA"
string "RISCO"
string "RISOS"
string "RITMO"
string "RITOS"
string "RIVAL"
string "RIXAS"
string "ROBOS"
string "ROBOT"
string "ROCHA"
string "RODAM"
string "RODAR"
string "RODAS"
string "RODEI"
string "RODOU"
string "ROGAI"
string "ROGUE"
string "ROJAS"
string "ROLAM"
string "ROLAR"
string "ROLHA"
string "ROLOS"
string "ROLOU"
string "ROMBO"
string "ROMEU"
string "ROMPA"
string "ROMPE"
string "ROMPI"
string "RONCA"
string "RONCO"
string "RONDA"
string "ROQUE"
string "ROSAS"
string "ROSCA"
string "ROSCO"
string "ROSES"
string "ROSNA"
string "ROSTO"
string "ROTAS"
string "ROTOR"
string "ROUBA"
string "ROUBE"
string "ROUBO"
string "ROUCA"
string "ROUCO"
string "ROUGE"
string "ROUND"
string "ROUPA"
string "ROXAS"
string "ROXOS"
string "RUBIS"
string "RUBOR"
string "RUDES"
string "RUELA"
string "RUFEM"
string "RUGAS"
string "RUGBI"
string "RUGIR"
string "RUIDO"
string "RUINA"
string "RUINS"
string "RUIVA"
string "RUIVO"
string "RULES"
string "RUMBA"
string "RUMOR"
string "RUMOS"
string "RUNAS"
string "RURAL"
string "RUSSA"
string "RUSSO"
string "SABAO"
string "SABEM"
string "SABER"
string "SABES"
string "SABIA"
string "SABIO"
string "SABOR"
string "SABRE"
string "SACAR"
string "SACHA"
string "SACOS"
string "SACOU"
string "SACRO"
string "SADIA"
string "SADIO"
string "SAFAR"
string "SAFOU"
string "SAFRA"
string "SAGAZ"
string "SAIAM"
string "SAIAS"
string "SAIBA"
string "SAIDA"
string "SAIDO"
string "SAIRA"
string "SALAO"
string "SALAS"
string "SALDO"
string "SALEM"
string "SALMO"
string "SALSA"
string "SALTA"
string "SALTE"
string "SALTO"
string "SALVA"
string "SALVE"
string "SALVO"
string "SAMBA"
string "SANSA"
string "SANTA"
string "SANTO"
string "SAPOS"
string "SAQUE"
string "SARAR"
string "SARNA"
string "SAROU"
string "SARRO"
string "SAUDA"
string "SAUDE"
string "SAUDO"
string "SAUNA"
string "SAXAO"
string "SCORE"
string "SECAM"
string "SECAO"
string "SECAR"
string "SECAS"
string "SECOS"
string "SECOU"
string "SEDAR"
string "SEDAS"
string "SEDUZ"
string "SEGUE"
string "SEGUI"
string "SEIOS"
string "SEITA"
string "SEIVA"
string "SEJAM"
string "SEJAS"
string "SELAR"
string "SELAS"
string "SELEM"
string "SELIM"
string "SELOS"
string "SELOU"
string "SELVA"
string "SEMEN"
string "SENAO"
string "SENDO"
string "SENHA"
string "SENIL"
string "SENSO"
string "SENTA"
string "SENTE"
string "SENTI"
string "SENTO"
string "SEPTO"
string "SEQUE"
string "SERAO"
string "SERAS"
string "SEREI"
string "SEREM"
string "SERES"
string "SERIA"
string "SERIE"
string "SERIO"
string "SERRA"
string "SERVA"
string "SERVE"
string "SERVI"
string "SERVO"
string "SESTA"
string "SETAS"
string "SETES"
string "SETOR"
string "SEXOS"
string "SEXTA"
string "SEXTO"
string "SHORT"
string "SHOWS"
string "SIDRA"
string "SIENA"
string "SIGAM"
string "SIGLA"
string "SIGMA"
string "SIGNE"
string "SIGNO"
string "SILAS"
string "SILOS"
string "SILVA"
string "SIMAO"
string "SIMBA"
string "SIMIO"
string "SINAI"
string "SINAL"
string "SINOS"
string "SINTA"
string "SINTO"
string "SIRIA"
string "SIRIO"
string "SIRVA"
string "SIRVO"
string "SITES"
string "SITIO"
string "SKATE"
string "SLIDE"
string "SOARA"
string "SOAVA"
string "SOBEM"
string "SOBRA"
string "SOBRE"
string "SOCAR"
string "SOCIA"
string "SOCIO"
string "SOCOS"
string "SOCOU"
string "SODIO"
string "SOFAS"
string "SOFIA"
string "SOFRA"
string "SOFRE"
string "SOFRI"
string "SOFRO"
string "SOGRA"
string "SOGRO"
string "SOLAR"
string "SOLAS"
string "SOLDA"
string "SOLDO"
string "SOLOS"
string "SOLTA"
string "SOLTE"
string "SOLTO"
string "SOMAM"
string "SOMAR"
string "SOMAS"
string "SOMEM"
string "SOMOS"
string "SONAR"
string "SONDA"
string "SONHA"
string "SONHE"
string "SONHO"
string "SOPAS"
string "SOPRA"
string "SOPRE"
string "SOPRO"
string "SOQUE"
string "SORRI"
string "SORTE"
string "SOSIA"
string "SOTAO"
string "SOUBE"
string "SOUSA"
string "SOUZA"
string "SPLIT"
string "SPRAY"
string "SUADA"
string "SUADO"
string "SUAVE"
string "SUBAM"
string "SUBIA"
string "SUBIR"
string "SUBIU"
string "SUCOS"
string "SUCRE"
string "SUDAO"
string "SUECA"
string "SUECO"
string "SUFLE"
string "SUGAM"
string "SUGAR"
string "SUGOU"
string "SUICA"
string "SUICO"
string "SUINA"
string "SUINO"
string "SUITE"
string "SUJAM"
string "SUJAR"
string "SUJAS"
string "SUJEI"
string "SUJOS"
string "SUJOU"
string "SULCO"
string "SUMAM"
string "SUMIA"
string "SUMIR"
string "SUMIU"
string "SUNGA"
string "SUPER"
string "SUPOE"
string "SUPOR"
string "SUPOS"
string "SUPUS"
string "SURDA"
string "SURDO"
string "SURFA"
string "SURFE"
string "SURGE"
string "SURJA"
string "SURRA"
string "SURTA"
string "SURTE"
string "SURTO"
string "SUSHI"
string "SUSTO"
string "SUTIA"
string "SUTIL"
string "SUTIS"
string "SUTRA"
string "TABOR"
string "TABUA"
string "TABUS"
string "TACAR"
string "TACAS"
string "TACOS"
string "TAIGA"
string "TALAO"
string "TALCO"
string "TALIO"
string "TALOS"
string "TAMOS"
string "TAMPA"
string "TAMPE"
string "TANCO"
string "TANGA"
string "TANGO"
string "TANJA"
string "TANTA"
string "TANTO"
string "TAPAR"
string "TAPAS"
string "TARDA"
string "TARDE"
string "TARJA"
string "TARTE"
string "TAXAS"
string "TAXIS"
string "TCHAU"
string "TEASE"
string "TEBAS"
string "TECER"
string "TECLA"
string "TECTO"
string "TEDIO"
string "TEIAS"
string "TELAO"
string "TELAS"
string "TELEX"
string "TELHA"
string "TEMAM"
string "TEMAS"
string "TEMEM"
string "TEMER"
string "TEMEU"
string "TEMIA"
string "TEMOR"
string "TEMOS"
string "TEMPO"
string "TENAZ"
string "TENDA"
string "TENDE"
string "TENDO"
string "TENHA"
string "TENHO"
string "TENIS"
string "TENOR"
string "TENRA"
string "TENSA"
string "TENSO"
string "TENTA"
string "TENTE"
string "TENTO"
string "TENUE"
string "TERAO"
string "TERAS"
string "TERCA"
string "TERCO"
string "TEREI"
string "TEREM"
string "TERES"
string "TERIA"
string "TERMO"
string "TERNA"
string "TERNO"
string "TERRA"
string "TESAO"
string "TESLA"
string "TESTA"
string "TESTE"
string "TETAS"
string "TETOS"
string "TETRA"
string "TEXTO"
string "TIANA"
string "TIARA"
string "TIBIA"
string "TIGRE"
string "TILDA"
string "TIMAO"
string "TIMES"
string "TIMOR"
string "TINHA"
string "TINTA"
string "TINTO"
string "TIPOS"
string "TIQUE"
string "TIRAM"
string "TIRAR"
string "TIRAS"
string "TIREI"
string "TIREM"
string "TIROS"
string "TIROU"
string "TITAS"
string "TITIA"
string "TITIO"
string "TIVER"
string "TOBIN"
string "TOCAM"
string "TOCAR"
string "TOCAS"
string "TOCHA"
string "TOCOU"
string "TODAS"
string "TODOS"
string "TOLAS"
string "TOLDO"
string "TOLOS"
string "TOMAM"
string "TOMAR"
string "TOMAS"
string "TOMBO"
string "TOMEI"
string "TOMEM"
string "TOMOU"
string "TONEL"
string "TONER"
string "TONGA"
string "TONTA"
string "TONTO"
string "TOPAR"
string "TOPEI"
string "TOPOU"
string "TOQUE"
string "TORAS"
string "TORAX"
string "TORCA"
string "TORCE"
string "TORCI"
string "TORCO"
string "TORNA"
string "TORNE"
string "TORNO"
string "TOROS"
string "TORRE"
string "TORSO"
string "TORTA"
string "TORTO"
string "TOSCA"
string "TOSCO"
string "TOSSE"
string "TOTAL"
string "TOTEM"
string "TOUCA"
string "TOURO"
string "TRACA"
string "TRACE"
string "TRACO"
string "TRADE"
string "TRAEM"
string "TRAGA"
string "TRAGO"
string "TRAIA"
string "TRAIO"
string "TRAIR"
string "TRAIU"
string "TRAJE"
string "TRAMA"
string "TRANS"
string "TRAPO"
string "TRARA"
string "TRATA"
string "TRATE"
string "TRATO"
string "TRAVA"
string "TRAVE"
string "TRECO"
string "TREMA"
string "TREME"
string "TREMO"
string "TRENO"
string "TRENS"
string "TREPA"
string "TRETA"
string "TREVA"
string "TREVO"
string "TREZE"
string "TRIBO"
string "TRICO"
string "TRIGO"
string "TRINA"
string "TRINI"
string "TRIPA"
string "TRIPE"
string "TROCA"
string "TROCO"
string "TROIA"
string "TRONO"
string "TROPA"
string "TROTE"
string "TRUFA"
string "TRUPE"
string "TRUTA"
string "TUBOS"
string "TUFAO"
string "TULIO"
string "TUMBA"
string "TUMOR"
string "TUNEL"
string "TURBA"
string "TURBO"
string "TURCA"
string "TURCO"
string "TURMA"
string "TURNE"
string "TURNO"
string "TURVA"
string "TUSSA"
string "TUTOR"
string "TUTTI"
string "UIVAR"
string "UIVOS"
string "ULTRA"
string "UMERO"
string "UMIDA"
string "UMIDO"
string "UNCAO"
string "UNHAS"
string "UNIAO"
string "UNICA"
string "UNICO"
string "UNIDA"
string "UNIDO"
string "UNIRA"
string "URANO"
string "URINA"
string "URNAS"
string "URSOS"
string "URUBU"
string "USADA"
string "USADO"
string "USARA"
string "USAVA"
string "USINA"
string "USUAL"
string "UTEIS"
string "UTERO"
string "VACAS"
string "VACUO"
string "VADIA"
string "VADIO"
string "VAGAM"
string "VAGAO"
string "VAGAR"
string "VAGAS"
string "VAGEM"
string "VAGOS"
string "VAGOU"
string "VAIAS"
string "VALAS"
string "VALEM"
string "VALER"
string "VALES"
string "VALEU"
string "VALHA"
string "VALHO"
string "VALIA"
string "VALOR"
string "VALSA"
string "VAMOS"
string "VAPOR"
string "VARAL"
string "VARAS"
string "VARGA"
string "VARIA"
string "VARRA"
string "VARRE"
string "VARRO"
string "VASCO"
string "VASOS"
string "VASTA"
string "VASTO"
string "VAZAR"
string "VAZEI"
string "VAZIA"
string "VAZIO"
string "VAZOU"
string "VEADO"
string "VEIAS"
string "VEJAM"
string "VELAS"
string "VELHA"
string "VELHO"
string "VELOZ"
string "VEMOS"
string "VENCA"
string "VENCE"
string "VENCI"
string "VENCO"
string "VENDA"
string "VENDE"
string "VENDI"
string "VENDO"
string "VENHA"
string "VENHO"
string "VENTA"
string "VENTO"
string "VERAO"
string "VERAS"
string "VERBA"
string "VERBO"
string "VERDE"
string "VEREI"
string "VEREM"
string "VERIA"
string "VERME"
string "VERNA"
string "VERNE"
string "VERSA"
string "VERSO"
string "VERTE"
string "VESGA"
string "VESGO"
string "VESPA"
string "VESTA"
string "VESTE"
string "VESTI"
string "VETAR"
string "VETOR"
string "VETOU"
string "VEZES"
string "VIADO"
string "VIAJA"
string "VIAJE"
string "VIAJO"
string "VIBRA"
string "VICIA"
string "VICIO"
string "VIDAS"
string "VIDEO"
string "VIDRO"
string "VIELA"
string "VIGAS"
string "VIGIA"
string "VIGIE"
string "VIGIO"
string "VIGOR"
string "VILAO"
string "VILAS"
string "VIMOS"
string "VINDA"
string "VINDE"
string "VINDO"
string "VINGA"
string "VINHA"
string "VINHO"
string "VINIL"
string "VINTE"
string "VIOLA"
string "VIRAL"
string "VIRAM"
string "VIRAO"
string "VIRAR"
string "VIREI"
string "VIREM"
string "VIRES"
string "VIRIA"
string "VIRIL"
string "VIROU"
string "VIRUS"
string "VISAO"
string "VISCO"
string "VISOR"
string "VISSE"
string "VISTA"
string "VISTE"
string "VISTO"
string "VITAL"
string "VITRO"
string "VIUVA"
string "VIUVO"
string "VIVAM"
string "VIVAS"
string "VIVAZ"
string "VIVEM"
string "VIVER"
string "VIVES"
string "VIVEU"
string "VIVIA"
string "VIVOS"
string "VIZIR"
string "VOADO"
string "VOARA"
string "VOAVA"
string "VOCAL"
string "VOCES"
string "VODCA"
string "VOGAL"
string "VOGUE"
string "VOLEI"
string "VOLTA"
string "VOLTE"
string "VOLTO"
string "VOLTS"
string "VOLVO"
string "VORAZ"
string "VOSSA"
string "VOSSO"
string "VOTAM"
string "VOTAR"
string "VOTEI"
string "VOTEM"
string "VOTOS"
string "VOTOU"
string "VOVOS"
string "VOZES"
string "VULGO"
string "VULVA"
string "WATTS"
string "WEBER"
string "XAMAS"
string "XAMPU"
string "XELIM"
string "XEQUE"
string "XEREZ"
string "XEROX"
string "XINGA"
string "XISTO"
string "XOGUM"
string "ZAIRE"
string "ZANGA"
string "ZEBRA"
string "ZELAR"
string "ZERAR"
string "ZEROS"
string "ZINCO"
string "ZIPER"
string "ZOADO"
string "ZOMBA"
string "ZOMBE"
string "ZONAS"
string "ZONZA"
string "ZONZO"
string "ZORRO"
string "ZUMBI"
