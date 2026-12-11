// =====================================================================
//  SIMPLE SIMULATOR - Processador ICMC  (versao completa)
//  Disciplina SSC0513 - Organizacao e Arquitetura de Computadores
//
//  Base: simple_simulator_template.c do repositorio
//        https://github.com/simoesusp/Processador-ICMC
//
//  O que foi feito sobre o template:
//   1) Implementados os ciclos de DECODE / EXECUTE / EXECUTE2 de todas
//      as instrucoes que estavam vazias: LOAD, STORE, LOADI, STOREI, MOV,
//      ADD/SUB/MUL/DIV/MOD/AND/OR/XOR/NOT, INC/DEC, CMP, CALL, RTS,
//      PUSH e POP.  Cada instrucao e' feita SO' com os sinais de controle
//      do caminho de dados (selM1..selM6, LoadXX, IncXX, RW), como no
//      diagrama do processador - nada de "reg[rx] = ..." direto.
//   2) Ligado o teclado no Mux2 (selM2 = sTECLADO), que era um TODO.
//   3) ULA: resultados limitados a 16 bits (como no hardware), carry
//      correto no ADD e flag de negativo no SUB.
//   4) OUTCHAR desenha numa "tela" de 40x30 caracteres no terminal, com
//      as 16 cores da paleta do processador (bits 11-8 da palavra).
//   5) INCHAR le o teclado sem travar (devolve 255 se nada foi
//      apertado), como no processador real.
//   6) O arquivo .mif pode ser passado na linha de comando.
//
//  Compilar (Linux / macOS):
//      gcc simple_simulator.c -O3 -o simple_simulator -lm
//  Compilar (Windows, MinGW):
//      gcc simple_simulator.c -O3 -o simple_simulator.exe -lm
//  Rodar:
//      ./simple_simulator termo.mif      (sem argumento: le cpuram.mif)
//  Teclas: as do jogo; Ctrl+C encerra. Depois do HALT: 'r' reinicia,
//  'q' sai.
// =====================================================================

// =====================================================================
//  COMO ESTE SIMULADOR FUNCIONA (leia antes do codigo)
// =====================================================================
//
//  1) O CAMINHO DE DADOS (o "hardware" que o C imita)
//
//     Registradores: r0..r7 (uso geral), PC (proxima instrucao),
//     IR (instrucao atual), SP (topo da pilha), MAR (endereco que veio
//     da memoria), FR (flags). Todos de 16 bits.
//     Seis multiplexadores (Mux1..Mux6) escolhem por onde cada dado passa:
//
//        PC ---+                      +------------------------------+
//        MAR --+                      |           MEMORIA            |
//        M4 ---+--> [Mux1] -- M1 ---->| endereco                     |
//        SP ---+                      |                              |
//                    M5 ------------->| dado a escrever (se RW = 1)  |
//                                     |                              |
//                                     | DATA_OUT (dado lido) --------+--> IR, PC, MAR,
//                                     +------------------------------+    Mux2, Mux6
//
//        r0..r7, FR --> [Mux3] -- M3 --+--> ULA (entrada x)
//                                      +--> Mux5
//        r0..r7, "1" -> [Mux4] -- M4 --+--> ULA (entrada y)
//                                      +--> Mux1, Mux2, SP
//
//        ULA, DATA_OUT, M4, SP, TECLADO --> [Mux2] -- M2 --> r0..r7
//        PC, M3                         --> [Mux5] -- M5 --> memoria
//        flags da ULA, DATA_OUT         --> [Mux6] -- M6 --> FR
//
//     Sinais de controle (a "Unidade de Controle" liga/desliga):
//        selM1..selM6 : qual entrada cada mux deixa passar
//        LoadReg[n]   : registrador n recebe M2 na proxima borda do clock
//        LoadIR, LoadPC, LoadMAR, LoadFR, LoadSP : idem para IR, PC, ...
//        IncPC, IncSP, DecSP : soma/subtrai 1 de PC ou SP
//        RW           : 0 = le a memoria, 1 = escreve a memoria
//        OP, carry    : qual conta a ULA faz
//
//  2) A UNIDADE DE CONTROLE (maquina de estados)
//
//        RESET --> FETCH --> DECODE --+--> FETCH  (a maioria das instrucoes:
//                    ^                |            LOADN, LOADI, STOREI, MOV,
//                    |                |            ADD..NOT, INC, CMP, JMP,
//                    |                |            PUSH, INCHAR, OUTCHAR, ...)
//                    |                |
//                    |                +--> EXECUTE --+--> FETCH
//                    |                |  (LOAD, STORE,  |   (RTS ainda faz
//                    |                |   CALL, POP,    +--> EXECUTE2 --> FETCH)
//                    |                |   RTS)
//                    |                +--> HALTED  (HALT: espera 'r' ou 'q')
//                    +---------------------------------------------------+
//
//     FETCH  : IR <- M[PC]; PC++         (busca a instrucao)
//     DECODE : olha o opcode (bits 15..10 do IR) e liga os sinais da
//              instrucao; instrucoes simples terminam aqui
//     EXECUTE / EXECUTE2 : ciclos extras de quem precisa de mais de um
//              acesso a memoria (ex.: LOAD precisa ler o endereco e
//              depois ler o dado)
//
//  3) UMA VOLTA DO "loop" = UM CICLO DE CLOCK, em 3 partes:
//
//     (a) BORDA DO CLOCK: os registradores com Load ligado recebem os
//         valores que o caminho de dados calculou na volta anterior.
//     (b) UNIDADE DE CONTROLE: o switch(state) liga os sinais do estado
//         atual e escolhe o proximo estado.
//     (c) CAMINHO DE DADOS: com esses sinais, calcula M1..M6, le a
//         memoria e faz a conta da ULA. O resultado so' entra nos
//         registradores na parte (a) da PROXIMA volta - igual ao hardware,
//         onde tudo muda junto na borda do clock.
//
//  4) EXEMPLO COMPLETO: a instrucao "loadn r1, #5" (2 palavras na memoria:
//     a instrucao em M[PC] e o numero 5 em M[PC+1])
//
//     volta 1, estado FETCH : selM1 = sPC, LoadIR = 1, IncPC = 1
//                             caminho de dados: DATA_OUT = M[PC] (instrucao)
//     volta 2, borda        : IR = instrucao, PC = PC + 1 (aponta para o 5)
//              estado DECODE: opcode = LOADN -> selM1 = sPC,
//                             selM2 = sDATA_OUT, LoadReg[1] = 1, IncPC = 1
//                             caminho de dados: DATA_OUT = M[PC] = 5, M2 = 5
//     volta 3, borda        : r1 = 5, PC = PC + 1 (proxima instrucao)
//              estado FETCH : busca a proxima instrucao ...
// =====================================================================

#define _CRT_SECURE_NO_WARNINGS   // Visual Studio: aceita fopen/fscanf

#define TAMANHO_PALAVRA 16
#define TAMANHO_MEMORIA 32768
#define MAX_VAL 65535

// Estados do Processador
#define STATE_RESET 0
#define STATE_FETCH 1
#define STATE_DECODE 2
#define STATE_EXECUTE 3
#define STATE_EXECUTE2 4
#define STATE_HALTED 5
//----------------

// Selecao do Mux1
#define sPC 0
#define sMAR 1
#define sM4 2
#define sSP 3

// Selecao do Mux2
#define sULA 0
#define sDATA_OUT 1
//#define sM4 2
//#define sSP 3
#define sTECLADO 4

// Selecao do Mux3 --> E' so' colocar: 0, 1, 2 ... 7  para selecionar os Registradores ou 8 para o FR

// Selecao do Mux4 --> E' so' colocar: 0, 1, 2 ... 7  para selecionar os Registradores ou 8 para entrar o nr. 1

// Selecao do Mux5
//#define sPC 0
#define sM3 1

// Selecao do Mux6
//#define sULA 0
//#define sDATA_OUT 1

// Opcodes das Instrucoes:
// Data Manipulation:
#define LOAD 48       // "110000"; -- LOAD Rx END  -- Rx <- M[END]  Format: < inst(6) | Rx(3) | xxxxxxx >  + 16bit END
#define STORE 49      // "110001"; -- STORE END Rx -- M[END] <- Rx  Format: < inst(6) | Rx(3) | xxxxxxx >  + 16bit END
#define LOADN 56      // "111000"; -- LOAD Rx Nr  (b0=0)   -- Rx <- Nr    ou   Load SP Nr (b0=1)  -- SP <- Nr    Format: < inst(6) | Rx(3) | xxxxxxb0 >  + 16bit Numero
#define LOADI 60      // "111100"; -- LOAD Rx Ry   -- Rx <- M[Ry]	Format: < inst(6) | Rx(3) | Ry(3) | xxxx >
#define STOREI 61     // "111101"; -- STORE Rx Ry  -- M[Rx] <- Ry	Format: < inst(6) | Rx(3) | Ry(3) | xxxx >
#define MOV	51        // "110011"; -- MOV Rx Ry    -- Rx <- Ry	  	Format: < inst(6) | Rx(3) | Ry(3) | xxxx >


// I/O Instructions:
#define OUTCHAR	50  // "110010"; -- OUTCHAR Rx Ry -- Video[Ry] <- Char(Rx)								Format: < inst(6) | Rx(3) | Ry(3) | xxxx >
#define INCHAR 53   // "110101"; -- INCHAR Rx     -- Rx[7..0] <- KeyPressed	Rx[15..8] <- 0's  Format: < inst(6) | Rx(3) | xxxxxxx >


// Aritmethic Instructions(All should begin wiht "10"):
#define ARITH 2
#define ADD 32      // "100000"; -- ADD Rx Ry Rz / ADDC Rx Ry Rz  	-- Rx <- Ry + Rz / Rx <- Ry + Rz + C  -- b0=Carry	  	Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| C >
#define SUB 33      // "100001"; -- SUB Rx Ry Rz / SUBC Rx Ry Rz  	-- Rx <- Ry - Rz / Rx <- Ry - Rz + C  -- b0=Carry	  	Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| C >
#define MULT 34     // "100010"; -- MUL Rx Ry Rz  / MUL Rx Ry Rz	-- Rx <- Ry * Rz / Rx <- Ry * Rz + C  -- b0=Carry		Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| C >
#define DIV	35      // "100011"; -- DIV Rx Ry Rz 			-- Rx <- Ry / Rz / Rx <- Ry / Rz + C  -- b0=Carry		Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| C >
#define INC	36      // "100100"; -- INC Rx / DEC Rx                 		-- Rx <- Rx + 1 / Rx <- Rx - 1  -- b6= INC/DEC : 0/1	Format: < inst(6) | Rx(3) | b6 | xxxxxx >
#define LMOD 37     // "100101"; -- MOD Rx Ry Rz   			-- Rx <- Ry MOD Rz 	  	Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| x >


// Logic Instructions (All should begin wiht "01"):
#define LOGIC 1
#define LAND 18     // "010010"; -- AND Rx Ry Rz  	-- Rz <- Rx AND Ry	Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| x >
#define LOR 19      // "010011"; -- OR Rx Ry Rz   	-- Rz <- Rx OR Ry		Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| x >
#define LXOR 20     // "010100"; -- XOR Rx Ry Rz  	-- Rz <- Rx XOR Ry	Format: < inst(6) | Rx(3) | Ry(3) | Rz(3)| x >
#define LNOT 21     // "010101"; -- NOT Rx Ry       	-- Rx <- NOT(Ry)		Format: < inst(6) | Rx(3) | Ry(3) | xxxx >
#define SHIFT 16    // "010000"; -- SHIFTL0 Rx,n / SHIFTL1 Rx,n / SHIFTR0 Rx,n / SHIFTR1 Rx,n / ROTL Rx,n / ROTR Rx,n
//           -- Format: < inst(6) | Rx(3) |  b6 b5 b4 | nnnn >
#define CMP 22      // "010110"; -- CMP Rx Ry  		-- Compare Rx and Ry and set FR :  FL = <...|over|carry|zero|equal|lesser|greater>	  Format: < inst(6) | Rx(3) | Ry(3) | xxxx >

// FLOW CONTROL Instructions:
#define JMP 2       // "000010"; -- JMP END    -- PC <- 16bit END 							  : b9-b6 = COND		Format: < inst(6) | COND(4) | xxxxxx >   + 16bit END
#define CALL 3      // "000011"; -- CALL END   -- M[SP] <- PC | SP-- | PC <- 16bit END   : b9-b6 = COND	  	Format: < inst(6) | COND(4) | xxxxxx >   + 16bit END
#define RTS	4       // "000100"; -- RTS        -- SP++ | PC <- M[SP] | b6=Rx/FR: 1/0	  							Format: < inst(6) | xxxxxxxxxx >
#define PUSH 5      // "000101"; -- PUSH Rx / PUSH FR  -- M[SP] <- Rx / M[SP] <- FR | SP-- 	  			  : b6=Rx/FR: 0/1		Format: < inst(6) | Rx(3) | b6 | xxxxxx >
#define POP	6       // "000110"; -- POP Rx  / POP FR   -- SP++ | Rx <- M[SP]  / FR <- M[SP]	  			  : b6=Rx/FR: 0/1		Format: < inst(6) | Rx(3) | b6 | xxxxxx >


// Control Instructions:
#define NOP	0       // "000000"; -- NOP            -- Do Nothing	 						Format: < inst(6) | xxxxxxxxxx >
#define HALT 15     // "001111"; -- HALT           -- Stop Here								Format: < inst(6) | xxxxxxxxxx >
#define SETC 8      // "001000"; -- CLEARC / SETC  -- Set/Clear Carry: b9 = 1-set; 0-clear	Format: < inst(6) | b9 | xxxxxxxxx >
#define BREAKP 14   // "001110"; -- BREAKP         -- Break Point: Pausa execussao			Format: < inst(6) | xxxxxxxxxx >

// Flag register
#define NEGATIVE 9
#define STACK_UNDERFLOW 8
#define STACK_OVERFLOW 7
#define DIV_BY_ZERO 6
#define ARITHMETIC_OVERFLOW 5
#define CARRY 4
#define ZERO 3
#define EQUAL 2
#define LESSER 1
#define GREATER 0

#include <stdlib.h>     // Rand
#include <stdio.h>      // Printf
#include <fcntl.h>      // Fileopen - Fileclose - fprintf - fscanf
#include <math.h>
#include <signal.h>

#ifdef _WIN32
	#include <windows.h>
	#include <conio.h>      // _kbhit() e _getch()
#else
	#include <termios.h>
	#include <unistd.h>
#endif

unsigned int MEMORY[TAMANHO_MEMORIA]; // Vetor que representa a Memoria de programa e de dados do Processador
int reg[8]; // 8 registradores

typedef struct _resultadoUla{
	unsigned int result;
	unsigned int auxFR;
} ResultadoUla;


//  Processa dados do Arquivo .MIF
void le_arquivo(const char *nome);

//processa uma linha completa e retorna o numero codificado
int processa_linha(char* linha);

// Funcao que separa somente o pedaco de interesse do IR;
int pega_pedaco(int ir, int a, int b);

// Rotate Left 16 bits
unsigned int rotl16(const unsigned int value, int shift);

// Rotate Right 16 bits
unsigned int rotr16(const unsigned int value, int shift);

// ULA
ResultadoUla ULA(unsigned int x, unsigned int y, unsigned int OP, int carry);

// Terminal: tela 40x30 e teclado
void terminal_inicia(const char *nome_arquivo);
void terminal_finaliza(void);
int  le_teclado(void);          // 255 se nenhuma tecla
int  espera_tecla(void);        // bloqueia ate' uma tecla
void video_outchar(int valor, int posicao);
void mostra_status(const char *msg);

int FR[16] = {0};  // Flag Register: <...|Negativo|StackUnderflow|StackOverflow|DivByZero|ArithmeticOverflow|carry|zero|equal|lesser|greater>

int main(int argc, char *argv[])
{
	int i=0;
	int key=0;    // Le Teclado
	// Registradores especiais do processador:
	//   PC  = endereco da proxima palavra a ser buscada
	//   IR  = instrucao que esta' sendo executada
	//   SP  = topo da pilha (aponta para a proxima posicao LIVRE)
	//   MAR = endereco lido da memoria (usado por LOAD e STORE)
	//   rx, ry, rz = numeros dos registradores que estao no IR
	//   COND = condicao do JMP/CALL (bits 9..6 do IR)
	//   RW = 0 le a memoria, 1 escreve; DATA_OUT = dado lido da memoria
	int PC=0, IR=0, SP=0, MAR=0, rx=0, ry=0, rz=0, COND=0, RW=0, DATA_OUT=0;
	// Sinais de Load/Inc/Dec: valem para a PROXIMA borda do clock
	int LoadPC=0, IncPC=0, LoadIR=0, LoadSP=0, IncSP=0, DecSP=0, LoadMAR=0, LoadFR=0;
	// M1..M6 = SAIDAS dos multiplexadores (os "fios" do caminho de dados)
	int M1=0, M2=0, M3=0, M4=0, M5=0, M6=0;
	// selM1..selM6 = qual entrada cada multiplexador deixa passar
	int selM1=0, selM2=0, selM3=0, selM4=0, selM5=0, selM6=0;
	int LoadReg[8] = {0};   // LoadReg[n] = 1 -> r[n] recebe M2 na borda
	int carry=0;// Flag do IR que indica se a ULA vai fazer operacao com carry ou nao
	int opcode=0;
	int temp=0;
	unsigned char state=0; // reset
	int OP=0;  // ULA
	int TECLADO=255;
	ResultadoUla resultadoUla;
	const char *arquivo = (argc > 1) ? argv[1] : "cpuram.mif";

	le_arquivo(arquivo);
	terminal_inicia(arquivo);

inicio:
	mostra_status("Rodando...   (Ctrl+C encerra)");

	state = STATE_RESET;

	// Loop principal do processador: Nunca para!!
	// Cada volta = 1 ciclo de clock: (a) borda, (b) controle, (c) dados.
loop:

	// ===== (a) Borda do clock: executa os Loads dos Registradores =====
	// Os valores usados aqui (DATA_OUT, M2, M4, M5, M6, M1) foram
	// calculados no fim da volta ANTERIOR, pelo caminho de dados.
	if(LoadIR) IR = DATA_OUT;

	if(LoadPC) PC = DATA_OUT;

	if(IncPC) PC++;

	if(LoadMAR) MAR = DATA_OUT;

	if(LoadSP) SP = M4;

	if(IncSP) SP++;

	if(DecSP) SP--;

	if(LoadFR)
		for(i=16; i--; )              // Converte o int M6 para o vetor FR
			FR[i] = pega_pedaco(M6,i,i); //  Tem que trasformar em Vetor

	// Carrega dados do Mux 2 para os registradores
	rx = pega_pedaco(IR,9,7);
	ry = pega_pedaco(IR,6,4);
	rz = pega_pedaco(IR,3,1);

	// Coloca valor do Mux2 para o registrador com Load
	if(LoadReg[rx]) reg[rx] = M2;

	// Operacao de Escrita da Memoria
	if (RW == 1) MEMORY[M1] = M5;

	// ---------------------------------------

	// Reinicializa os Loads dos registradores: cada sinal vale so' por
	// um ciclo. O estado atual liga de novo os que precisar.
	for(i=0;i<8;i++)
		LoadReg[i] = 0;

	RW = 0;

	LoadIR  = 0;
	LoadMAR = 0;
	LoadPC  = 0;
	IncPC   = 0;
	LoadSP  = 0;
	IncSP   = 0;
	DecSP   = 0;
	LoadFR  = 0;


	// ===== (b) Maquina de Controle: decide os sinais deste ciclo =====
	// Cada "case" e' um estado. Nele so' se ligam sinais (selMx, LoadXX,
	// IncXX, RW, OP) e se escolhe o proximo estado; quem move os dados e'
	// o caminho de dados (parte c) e a borda do clock (parte a).
	switch(state)
	{
		case STATE_RESET:
			// Reinicializa os registradores
			for(i=0;i<8;i++) {
				reg[i] = 0;
				LoadReg[i] = 0;
			}
			for(i=0;i<16;i++)
				FR[i] = 0;

			PC = 0;  // inicializa na linha Zero da memoria -> Programa tem que comecar na linha Zero !!
			IR = 0;
			MAR = 0;
			SP = TAMANHO_MEMORIA -1;

			RW = 0;
			DATA_OUT = 0;  // Barramento de saida de Dados da Memoria

			LoadIR  = 0;
			LoadMAR = 0;
			LoadPC  = 0;
			IncPC   = 0;
			LoadSP  = 0;
			IncSP   = 0;
			DecSP   = 0;
			LoadFR  = 0;
			selM1   = sPC;
			selM2   = sDATA_OUT;
			selM3   = 0;  // Pode por direto o nr. do Regisrador
			selM4   = 0;  // Pode por direto o nr. do Regisrador
			selM5   = sM3;
			selM6   = sULA;

			// -----------------------------
			state=STATE_FETCH;
			break;

		case STATE_FETCH:
			// ----- Ciclo de Busca: --------
			// IR = MEMORY[PC];  PC++;
			selM1 = sPC;
			RW = 0;
			LoadIR = 1;
			IncPC = 1;

			// ----------- -- ---------------
			state=STATE_DECODE;
			break;

		case STATE_DECODE:

			// Case das instrucoes: os 6 bits mais altos do IR dizem qual e'
			// a instrucao. ex.: IR = 111000 001 0000000 -> opcode 56 = LOADN,
			// rx = 001 = r1  (o numero vem na palavra seguinte da memoria)
			opcode = pega_pedaco(IR,15,10);

			switch(opcode){
				case INCHAR:
					// reg[rx] = tecla (255 se nenhuma tecla estiver apertada)
					TECLADO = le_teclado();
					TECLADO = pega_pedaco(TECLADO,7,0);
					selM2 = sTECLADO;
					LoadReg[rx] = 1;

					// -----------------------------
					state=STATE_FETCH;
					break;

				case OUTCHAR:
					// Video[reg[ry]] = reg[rx]   (char nos bits 7-0, cor nos bits 15-8)
					video_outchar(reg[rx], reg[ry]);
					// -----------------------------
					state=STATE_FETCH;
					break;

				case LOADN:
					// reg[rx] = MEMORY[PC];
					// PC++;
					selM1 = sPC;
					RW = 0;
					selM2 = sDATA_OUT;
					LoadReg[rx] = 1;
					IncPC = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case LOAD:
					// Ciclo 1:  MAR = MEMORY[PC];  PC++;   (busca o endereco)
					selM1 = sPC;
					RW = 0;
					LoadMAR = 1;
					IncPC = 1;
					// -----------------------------
					state=STATE_EXECUTE;
					break;

				case STORE:
					// Ciclo 1:  MAR = MEMORY[PC];  PC++;   (busca o endereco)
					selM1 = sPC;
					RW = 0;
					LoadMAR = 1;
					IncPC = 1;
					// -----------------------------
					state=STATE_EXECUTE;
					break;

				case LOADI:
					// reg[rx] = MEMORY[reg[ry]];
					// endereco vem de Ry pelo Mux4 -> Mux1; dado volta pelo Mux2
					selM4 = ry;
					selM1 = sM4;
					RW = 0;
					selM2 = sDATA_OUT;
					LoadReg[rx] = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case STOREI:
					// MEMORY[reg[rx]] = reg[ry];
					// endereco: Rx pelo Mux4 -> Mux1; dado: Ry pelo Mux3 -> Mux5
					selM4 = rx;
					selM1 = sM4;
					selM3 = ry;
					selM5 = sM3;
					RW = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case MOV:
					// bits 1-0 do IR: 00 -> MOV Rx,Ry   01 -> MOV Rx,SP   11 -> MOV SP,Rx
					switch(pega_pedaco(IR,1,0))
					{	case 0:     // reg[rx] = reg[ry];
							selM4 = ry;
							selM2 = sM4;
							LoadReg[rx] = 1;
							break;
						case 1:     // reg[rx] = SP;
							selM2 = sSP;
							LoadReg[rx] = 1;
							break;
						default:    // SP = reg[rx];
							selM4 = rx;
							LoadSP = 1;
							break;
					}
					// -----------------------------
					state=STATE_FETCH;
					break;

				case ADD:
				case SUB:
				case MULT:
				case DIV:
				case LMOD:
				case LAND:
				case LOR:
				case LXOR:
				case LNOT:
					// reg[rx] = reg[ry] OP reg[rz];  FR = flags da ULA
					// Ry entra na ULA pelo Mux3 e Rz pelo Mux4; o opcode e' a operacao
					selM3 = ry;
					selM4 = rz;
					OP = opcode;
					carry = pega_pedaco(IR,0,0);   // b0 = usa o carry (ADDC, SUBC...)
					selM2 = sULA;
					LoadReg[rx] = 1;
					selM6 = sULA;
					LoadFR = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case INC:
					// reg[rx]++ (b6 = 0)  ou  reg[rx]-- (b6 = 1)
					// Mux4 = 8 coloca a constante 1 na entrada da ULA
					selM3 = rx;
					selM4 = 8;
					if(pega_pedaco(IR,6,6) == 0) OP = ADD;
					else OP = SUB;
					carry = 0;
					selM2 = sULA;
					LoadReg[rx] = 1;
					selM6 = sULA;
					LoadFR = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case CMP:   // seta 3 flags: maior, menor ou igual
					// FR = compara(reg[rx], reg[ry]); nenhum registrador muda
					selM3 = rx;
					selM4 = ry;
					OP = CMP;
					carry = 0;
					selM6 = sULA;
					LoadFR = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case SHIFT:

					switch(pega_pedaco(IR,6,4))
					{   case 0: reg[rx] = reg[rx] << pega_pedaco(IR,3,0);           break;
						case 1: reg[rx] = ~((~(reg[rx]) << pega_pedaco(IR,3,0)));   break;
						case 2: reg[rx] = reg[rx] >> pega_pedaco(IR,3,0);           break;
						case 3: reg[rx] = ~((~(reg[rx]) >> pega_pedaco(IR,3,0)));   break;
						default:
								if(pega_pedaco(IR,6,5)==2) // ROTATE LEFT
									reg[rx] = rotl16(reg[rx],pega_pedaco(IR,3,0));
								else
									reg[rx] = rotr16(reg[rx],pega_pedaco(IR,3,0));
								break;
					}
					reg[rx] &= MAX_VAL;    // registrador tem 16 bits
					FR[3] = 0; // -- FR = <...|zero|equal|lesser|greater>
					if(reg[rx] == 0)
						FR[3] = 1;  // Se resultado = 0, seta o Flag de Zero

					// -----------------------------
					state=STATE_FETCH;
					break;

				case JMP:
					COND = pega_pedaco(IR,9,6);

					if((COND == 0)                       	                      // NO COND
							|| (FR[0]==1 && (COND==7))                            // GREATER
							|| ((FR[2]==1 || FR[0]==1) && (COND==9))              // GREATER EQUAL
							|| (FR[1]==1 && (COND==8))                            // LESSER
							|| ((FR[2]==1 || FR[1]==1) && (COND==10))             // LESSER EQUAL
							|| (FR[2]==1 && (COND==1))                            // EQUAL
							|| (FR[2]==0 && (COND==2))                            // NOT EQUAL
							|| (FR[3]==1 && (COND==3))                            // ZERO
							|| (FR[3]==0 && (COND==4))                            // NOT ZERO
							|| (FR[4]==1 && (COND==5))                            // CARRY
							|| (FR[4]==0 && (COND==6))                            // NOT CARRY
							|| (FR[5]==1 && (COND==11))                           // OVERFLOW
							|| (FR[5]==0 && (COND==12))                           // NOT OVERFLOW
							|| (FR[6]==1 && (COND==14))                           // DIVBYZERO (FR[6])
							|| (FR[9]==1 && (COND==13)))                          // NEGATIVO  (FR[9])
					{ // PC = MEMORY[PC];
						selM1 = sPC;
						RW = 0;
						LoadPC = 1;
					}
					else
						//PC++;   (pula a palavra com o endereco)
						IncPC = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case CALL:
					// Pilha no CALL (ex.: "call Sub" no endereco 100):
					//   M[100] = instrucao CALL, M[101] = endereco de Sub.
					//   Depois do FETCH, PC = 101. O CALL guarda 101 na pilha
					//   e pula para Sub. O RTS tira o 101 da pilha e soma 1:
					//   volta para 102, a instrucao depois do call.
					//        antes           depois do CALL
					//      SP -> [livre]       [ 101 ]   <- guardado
					//                     SP-> [livre]
					COND = pega_pedaco(IR,9,6);

					if((COND == 0)
							|| (FR[0]==1 && (COND==7))
							|| ((FR[2]==1 || FR[0]==1) && (COND==9))
							|| (FR[1]==1 && (COND==8))
							|| ((FR[2]==1 || FR[1]==1) && (COND==10))
							|| (FR[2]==1 && (COND==1))
							|| (FR[2]==0 && (COND==2))
							|| (FR[3]==1 && (COND==3))
							|| (FR[3]==0 && (COND==4))
							|| (FR[4]==1 && (COND==5))
							|| (FR[4]==0 && (COND==6))
							|| (FR[5]==1 && (COND==11))
							|| (FR[5]==0 && (COND==12))
							|| (FR[6]==1 && (COND==14))
							|| (FR[9]==1 && (COND==13)))
					{	// Ciclo 1:  MEMORY[SP] = PC;  SP--;
						// (PC aponta para a palavra com o endereco da subrotina;
						//  o RTS soma 1 nele na volta)
						selM1 = sSP;
						selM5 = sPC;
						RW = 1;
						DecSP = 1;
						state=STATE_EXECUTE;
					}
					else
					{	//PC++;   (pula a palavra com o endereco)
						IncPC = 1;
						state=STATE_FETCH;
					}
					// -----------------------------
					break;

				case PUSH:
					// MEMORY[SP] = reg[rx]  (b6 = 0)  ou  MEMORY[SP] = FR  (b6 = 1);  SP--;
					selM1 = sSP;
					RW = 1;
					if(pega_pedaco(IR,6,6) == 0)
						selM3 = rx;
					else
						selM3 = 8;      // Mux3 = 8 seleciona o FR
					selM5 = sM3;
					DecSP = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case POP:
					// Ciclo 1: SP++;
					IncSP = 1;
					// -----------------------------
					state=STATE_EXECUTE;
					break;

				case RTS:
					// Ciclo 1: SP++;
					IncSP = 1;
					// -----------------------------
					state=STATE_EXECUTE;
					break;

				case SETC:
					FR[4] = pega_pedaco(IR,9,9);
					// -----------------------------
					state=STATE_FETCH;
					break;

				case HALT:
					// -----------------------------
					state=STATE_HALTED;
					break;

				case NOP:
					// -----------------------------
					state=STATE_FETCH;
					break;

				case BREAKP:
					mostra_status("BREAKPOINT: aperte uma tecla para continuar");
					key = espera_tecla();
					mostra_status("Rodando...   (Ctrl+C encerra)");
					// -----------------------------
					state=STATE_FETCH;
					break;

				default:

					state=STATE_FETCH;
					break;
			}
			// -----------------------------
			break;

		case STATE_EXECUTE:
			// -----------------------------
			switch(opcode){
				case LOAD:
					// Ciclo 2: reg[rx] = MEMORY[MAR];
					selM1 = sMAR;
					RW = 0;
					selM2 = sDATA_OUT;
					LoadReg[rx] = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case STORE:
					// Ciclo 2: MEMORY[MAR] = reg[rx];
					selM1 = sMAR;
					selM3 = rx;
					selM5 = sM3;
					RW = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case CALL:
					// Ciclo 2: PC = MEMORY[PC];   (salta para a subrotina)
					selM1 = sPC;
					RW = 0;
					LoadPC = 1;
					// -----------------------------
					state=STATE_FETCH;
					break;

				case POP:
					// Ciclo 2: reg[rx] = MEMORY[SP] (b6 = 0)  ou  FR = MEMORY[SP] (b6 = 1)
					selM1 = sSP;
					RW = 0;
					if(pega_pedaco(IR,6,6) == 0) {
						selM2 = sDATA_OUT;
						LoadReg[rx] = 1;
					}
					else {
						selM6 = sDATA_OUT;   // Mux6 pega o FR da memoria
						LoadFR = 1;
					}
					// -----------------------------
					state=STATE_FETCH;
					break;

				case RTS:
					// Ciclo 2: PC = MEMORY[SP];
					selM1 = sSP;
					RW = 0;
					LoadPC = 1;
					// -----------------------------
					state=STATE_EXECUTE2;
					break;

				case PUSH:
					// (PUSH termina no DECODE)
					state=STATE_FETCH;
					break;

				default:
					state=STATE_FETCH;
					break;
			}
			break;

		case STATE_EXECUTE2:
			// RTS, ciclo 3: PC++;  (pula a palavra com o endereco do CALL)
			IncPC = 1;
			// -----------------------------
			state=STATE_FETCH;
			break;

		case STATE_HALTED:
			mostra_status("HALT: 'r' reinicia, 'q' sai");
			do {
				key = espera_tecla();
			} while (key != 'r' && key != 'q' && key != 'R' && key != 'Q');
			if (key == 'r' || key == 'R') goto inicio;
			goto fim;

		default:
			break;
	}

	// ===== (c) Caminho de dados (logica combinacional) =====
	// Calcula as saidas dos multiplexadores, le a memoria e faz a conta
	// da ULA com os sinais ligados na parte (b). A ORDEM importa, porque
	// um fio depende de outro:  M4 -> M1 -> leitura (DATA_OUT) -> M3 ->
	// ULA -> M2 / M5 / M6. Os registradores so' mudam na proxima borda.

	// Selecao do Mux4   --> Tem que vir antes do M1 e do M2 que usam M4
	if(selM4 == 8) M4 = 1;  // Seleciona 1 para fazer INC e DEC
	else M4 = reg[selM4];

	// Selecao do Mux1
	if      (selM1 == sPC)  M1 = PC;
	else if (selM1 == sMAR) M1 = MAR;
	else if (selM1 == sM4)  M1 = M4;
	else if (selM1 == sSP)  M1 = SP;

	if(M1 >= TAMANHO_MEMORIA || M1 < 0) {
		terminal_finaliza();
		printf("\n\nUltrapassou limite da memoria (endereco %d, PC = %d)\n", M1, PC);
		exit(1);
	}

	// Operacao de Leitura da Memoria
	if (RW == 0) DATA_OUT = MEMORY[M1];  // Tem que vir antes do M2 que usa DATA_OUT

	// Selecao do Mux3  --> Tem que vir antes da ULA e do M5
	// Converte o vetor FR para int
	temp = 0;
	for(i=16; i--; )
		temp = temp + (FR[i] << i);

	if(selM3 == 8) M3 = temp;  // Seleciona com 8 o FR
	else M3 = reg[selM3];

	// Operacao da ULA
	resultadoUla = ULA(M3, M4, OP, carry);

	// Selecao do Mux2
	if      (selM2 == sULA) M2 = resultadoUla.result;
	else if (selM2 == sDATA_OUT) M2 = DATA_OUT;
	else if (selM2 == sM4)  M2 = M4;
	else if (selM2 == sTECLADO) M2 = TECLADO;   // teclado entra pelo Mux2
	else if (selM2 == sSP)  M2 = SP;

	// Selecao do Mux5
	if (selM5 == sPC) M5 = PC;
	else if (selM5 == sM3) M5 = M3;

	// Selecao do Mux6
	if (selM6 == sULA) M6 = resultadoUla.auxFR;   // flags vindas da ULA
	else if (selM6 == sDATA_OUT) M6 = DATA_OUT;   // POP FR: flags vindas da memoria

	goto loop;

fim:
	terminal_finaliza();
	return 0;
}

//  Processa dados do Arquivo .MIF
//  O .mif gerado pelo montador tem um cabecalho (WIDTH, DEPTH, ...) e
//  depois uma linha por palavra da memoria, em binario:
//      0:1110000010000000;      <- endereco 0 = loadn r1, ...
//      1:0000000000000101;      <- endereco 1 = numero 5
//  A leitura so' comeca quando aparece a primeira linha "0:".
void le_arquivo(const char *nome){
	FILE *stream;   // Declara ponteiro para o arquivo
	int i, j;
	int processando = 0; // Flag para varrer o arquivo .mif e tirar o cabecalho

	if ( (stream = fopen(nome,"r")) == NULL)  // Abre o arquivo para leitura
	{
		printf("Erro: nao consegui abrir o arquivo '%s'!\n", nome);
		exit(1);
	}

	char linha[110];
	j = 0;

	while (fscanf(stream,"%109s", linha)!=EOF)   // Le palavra por palavra ate' o final do arquivo
	{
		char letra[2] = {'0', '0'};

		if (!processando) {
			i = 0;
			do  {   // Busca por sequencias de caracteres para catar inicio do codigo
				letra[0] = letra[1];
				letra[1] = linha[i];
				if ((letra[0]=='0') && (letra[1]==':') )  // Cata primeira linha de codigo comecando com "0:"
				{
					processando = 1;
					j = 0;
				}
				i++;
			} while (linha[i] != '\0');

		}

		// O montador novo gera .mif de 64K palavras: so' as 32K primeiras cabem aqui
		if (processando && (j < TAMANHO_MEMORIA)) {
			MEMORY[j] = processa_linha(linha);
			if (MEMORY[j] == (unsigned int)-1) {
				printf("Linha invalida (%d): '%s'\n", j, linha);
			}
			j++;
		}

	}
	fclose(stream);  // Nunca esqueca um arquivo aberto!!
}

//processa uma linha completa e retorna o numero codificado
//retorna -1 em caso de erro
//NOTA: Assume radix=BIN no arquivo .MIF
//  ex.: "1:0000000000000101;" -> pula ate' o ':' e le os 16 bits -> 5
int processa_linha(char* linha) {
	int i=0;
	int j=0;
	int valor=0;
	//procura o inicio do numero
	while (linha[i] != ':') {
		if (linha[i] == 0) {
			return -1;
		}
		i++;
	}

	valor = 0;
	for (j=0;j<16;j++) { //le a palavra toda
		valor <<= 1; //shifta pra esquerda entrando 0
		valor += linha[i+j+1] - '0'; //converte char pra numero 0 ou 1 o bit 15-k da palavra
	}

	return valor;
}

// Funcao que separa somente o pedaco de interesse do IR;
//  ex.: IR = 1110 0000 1000 0000 (loadn r1)
//       pega_pedaco(IR,15,10) = 111000 = 56 (opcode LOADN)
//       pega_pedaco(IR, 9, 7) = 001    = 1  (rx = r1)
int pega_pedaco(int ir, int a, int b) {
	// Retira o numero entre os bits a e b do IR: shift de b posicoes para a
	// direita e mascara com (a-b+1) bits 1.   ex.: Rx = (IR >> 7) & 0x7
	int mascara = (1 << (a-b+1)) - 1;
	return (ir >> b) & mascara;
}

// Rotate Left 16 bits
unsigned int rotl16(const unsigned int value, int shift) {
	shift &= 15;
	if (shift == 0)
		return value & MAX_VAL;
	return ((value << shift) | ((value & MAX_VAL) >> (16 - shift))) & MAX_VAL;
}

// Rotate Right 16 bits
unsigned int rotr16(const unsigned int value, int shift) {
	shift &= 15;
	if (shift == 0)
		return value & MAX_VAL;
	return (((value & MAX_VAL) >> shift) | (value << (16 - shift))) & MAX_VAL;
}

// ULA: recebe x (Mux3), y (Mux4), a operacao e se usa o carry.
// Devolve o resultado (16 bits) e as novas flags (auxFR).
//   Flags (bit do FR): 0 maior, 1 menor, 2 igual  (so' o CMP liga)
//                      3 zero, 4 carry, 5 overflow aritmetico,
//                      6 divisao por zero, 9 negativo
//   ex.: ADD 65535 + 1 = 65536 -> nao cabe em 16 bits -> carry = 1 e o
//        resultado vira 0 (o 17o bit e' descartado) -> zero = 1
//   ex.: CMP 5, 3 -> maior = 1, menor = 0, igual = 0
//   Os 2 bits mais altos do opcode dizem o tipo: 10 = aritmetica,
//   01 = logica (inclui o CMP).
ResultadoUla ULA(unsigned int x, unsigned int y, unsigned int OP, int carry) {
	unsigned int auxFRbits[16]={0};
	unsigned int result = 0;

	switch(pega_pedaco(OP, 5, 4)) {
		case ARITH:
			switch(OP) {
				case ADD:
					if(carry==1)
						result = x+y+FR[CARRY];
					else
						result = x+y;
					if(result > MAX_VAL){   // passou de 16 bits: Carry
						auxFRbits[CARRY] = 1;
						result &= MAX_VAL;   // fica so' com os 16 bits de baixo
					}else
						auxFRbits[CARRY] = 0;
					break;
				case SUB:
					if(carry==1)
						result = x-y+FR[CARRY];
					else
						result = x-y;
					if(x < y + (carry==1 ? FR[CARRY] : 0))   // resultado negativo
						auxFRbits[NEGATIVE] = 1;
					else
						auxFRbits[NEGATIVE] = 0;
					result &= MAX_VAL;        // complemento de 2 em 16 bits
					break;
				case MULT:
					if(carry==1)
						result = x*y+FR[CARRY];
					else
						result = x*y;
					if(result > MAX_VAL)    // Arithmetic overflow
						auxFRbits[ARITHMETIC_OVERFLOW] = 1;
					else
						auxFRbits[ARITHMETIC_OVERFLOW] = 0;
					result &= MAX_VAL;
					break;
				case DIV:
					if(y==0) {
						result = 0;
						auxFRbits[DIV_BY_ZERO] = 1;
					}else {
						result = x/y;
						auxFRbits[DIV_BY_ZERO] = 0;
					}
					break;
				case LMOD:
					if(y==0) {
						result = 0;
						auxFRbits[DIV_BY_ZERO] = 1;
					}else {
						result = x%y;
						auxFRbits[DIV_BY_ZERO] = 0;
					}
					break;
				default:
					result = x;
			}
			if(result==0)
				auxFRbits[ZERO] = 1;
			else
				auxFRbits[ZERO] = 0;

			break;
		case LOGIC:
			if(OP==CMP)
			{
				result = x;
				if(x>y){
					auxFRbits[GREATER] = 1;
					auxFRbits[LESSER] = 0;
					auxFRbits[EQUAL] = 0;
				}else if(x<y){
					auxFRbits[GREATER] = 0;
					auxFRbits[LESSER] = 1;
					auxFRbits[EQUAL] = 0;
				}else{
					auxFRbits[GREATER] = 0;
					auxFRbits[LESSER] = 0;
					auxFRbits[EQUAL] = 1;
				}
			}else{
				switch(OP) {
					case LAND:
						result = x & y;
						break;
					case LXOR:
						result = x ^ y;
						break;
					case LOR:
						result = x | y;
						break;
					case LNOT:
						// ~x -> 000000101 para 111111010
						// & MAX_VAL -> para garantir que vai ficar menor igual que 65535
						result = ~x & MAX_VAL;
						break;
					default:
						result = x;
				}
				if(result==0)
					auxFRbits[ZERO] = 1;
				else
					auxFRbits[ZERO] = 0;
			}
			break;
	}

	unsigned int auxFR = 0;
	for(int i=16; i--; )
		auxFR = auxFR + (auxFRbits[i] << i);

	ResultadoUla resultadoUla;
	resultadoUla.result = result & MAX_VAL;
	resultadoUla.auxFR = auxFR;
	return resultadoUla;
}


// =====================================================================
//  TERMINAL: tela de video 40x30 e teclado
//  A tela e' desenhada com codigos ANSI (posicao do cursor e cor).
//  A palavra do OUTCHAR tem o caractere nos bits 7-0 e a cor nos 11-8.
// =====================================================================

#define VIDEO_LIN0 2   // linha do terminal onde comeca a tela (1 = moldura)
#define VIDEO_COL0 2   // coluna do terminal onde comeca a tela

// Paleta de 16 cores do Processador ICMC (mesma ordem do simulador:
// 0 branco, 1 marrom, 2 verde, 3 oliva, 4 azul marinho, 5 roxo, 6 teal,
// 7 prata, 8 cinza, 9 vermelho, 10 lima, 11 amarelo, 12 azul, 13 rosa,
// 14 aqua, 15 preto - desenhado cinza escuro para aparecer no fundo preto)
static const unsigned char paleta[16][3] = {
	{255,255,255}, {165, 42, 42}, {  0,255,  0}, {107,142, 35},
	{ 35, 35,142}, {135, 31,120}, {  0,128,128}, {230,232,250},
	{190,190,190}, {255,  0,  0}, { 50,205, 50}, {255,255,  0},
	{  0,  0,255}, {255, 28,174}, {122,219,147}, { 32, 32, 32}
};

#ifdef _WIN32
static DWORD modo_console_antigo;
#else
static struct termios termios_antigo;
#endif
static int terminal_ativo = 0;
static int polls_vazios = 0;

static void ao_sinal(int sig) {
	(void)sig;
	terminal_finaliza();
	exit(0);
}

// terminal_inicia: deixa o teclado "cru" (cada tecla chega na hora, sem
// esperar ENTER e sem eco na tela), limpa o terminal e desenha a moldura
// de 40x30 da tela do processador.
// Codigos ANSI usados: \033[2J limpa, \033[L;CH move o cursor para a
// linha L, coluna C, \033[?25l esconde o cursor, \033[0m volta a cor.
void terminal_inicia(const char *nome_arquivo) {
	int i;
#ifdef _WIN32
	HANDLE h = GetStdHandle(STD_OUTPUT_HANDLE);
	GetConsoleMode(h, &modo_console_antigo);
	SetConsoleMode(h, modo_console_antigo | 0x0004);  // ENABLE_VIRTUAL_TERMINAL_PROCESSING
	SetConsoleOutputCP(65001);
#else
	struct termios novo;
	tcgetattr(STDIN_FILENO, &termios_antigo);
	novo = termios_antigo;
	novo.c_lflag &= ~(ICANON | ECHO);   // le tecla a tecla, sem eco
	novo.c_iflag &= ~(ICRNL);           // ENTER chega como 13 (como no processador)
	novo.c_cc[VMIN] = 0;                // read() nao bloqueia
	novo.c_cc[VTIME] = 0;
	tcsetattr(STDIN_FILENO, TCSANOW, &novo);
#endif
	terminal_ativo = 1;
	signal(SIGINT, ao_sinal);

	// limpa o terminal, esconde o cursor e desenha a moldura da tela
	printf("\033[0m\033[2J\033[?25l\033[1;1H+");
	for(i = 0; i < 40; i++) printf("-");
	printf("+");
	for(i = 0; i < 30; i++)
		printf("\033[%d;1H|\033[%d;%dH|", VIDEO_LIN0 + i, VIDEO_LIN0 + i, VIDEO_COL0 + 40);
	printf("\033[%d;1H+", VIDEO_LIN0 + 30);
	for(i = 0; i < 40; i++) printf("-");
	printf("+\033[%d;1HProcessador ICMC - Simple Simulator  [%s]", VIDEO_LIN0 + 31, nome_arquivo);
	fflush(stdout);
}

void terminal_finaliza(void) {
	if(!terminal_ativo) return;
	terminal_ativo = 0;
	printf("\033[0m\033[?25h\033[%d;1H\n", VIDEO_LIN0 + 33);
	fflush(stdout);
#ifdef _WIN32
	SetConsoleMode(GetStdHandle(STD_OUTPUT_HANDLE), modo_console_antigo);
#else
	tcsetattr(STDIN_FILENO, TCSANOW, &termios_antigo);
#endif
}

void mostra_status(const char *msg) {
	printf("\033[0m\033[%d;1H\033[K%s", VIDEO_LIN0 + 32, msg);
	fflush(stdout);
}

// video_outchar: o OUTCHAR do processador.
//   ex.: valor = 'A' + 512 (verde), posicao = 170
//        -> linha 170/40 = 4, coluna 170%40 = 10, cor (512>>8)&15 = 2
//        -> escreve um 'A' verde nessa linha e coluna do terminal
void video_outchar(int valor, int posicao) {
	int c, cor;
	if(posicao < 0 || posicao > 1199) {        // fora da tela 40x30
		printf("\033[0m\033[%d;1H\033[KERRO: OUTCHAR na posicao %d", VIDEO_LIN0 + 33, posicao);
		fflush(stdout);
		return;
	}
	c   = valor & 0x7F;           // bits 7-0: codigo ASCII
	cor = (valor >> 8) & 0x0F;    // bits 11-8: cor (paleta de 16 cores)
	if(c < 32 || c > 126) c = ' ';
	printf("\033[%d;%dH\033[38;2;%d;%d;%dm%c",
		VIDEO_LIN0 + posicao / 40, VIDEO_COL0 + posicao % 40,
		paleta[cor][0], paleta[cor][1], paleta[cor][2], c);
	fflush(stdout);
}

// Le uma tecla sem esperar. Devolve 255 se nada foi apertado.
// (E' o que o INCHAR do processador real faz: o programa fica num laco
//  lendo ate' vir algo diferente de 255.)
int le_teclado(void) {
	int c = 255;
#ifdef _WIN32
	if(_kbhit()) {
		c = _getch();
		if(c == 0 || c == 224) { _getch(); c = 255; }   // setas, F1..: ignora
	}
#else
	unsigned char b;
	if(read(STDIN_FILENO, &b, 1) == 1) {
		c = b;
		if(c == 27) {                     // ESC + sequencia (setas): descarta o resto
			while(read(STDIN_FILENO, &b, 1) == 1) ;
		}
		else if(c == 10) c = 13;          // por garantia: ENTER = 13
	}
#endif
	if(c == 255) {
		// processador "ocioso" esperando tecla: alivia a CPU do computador
		if(++polls_vazios >= 2000) {
			polls_vazios = 0;
#ifdef _WIN32
			Sleep(1);
#else
			usleep(1000);
#endif
		}
	}
	else polls_vazios = 0;
	return c;
}

int espera_tecla(void) {
	int c;
	do {
		c = le_teclado();
	} while(c == 255);
	return c;
}
