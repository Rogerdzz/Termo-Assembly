"""
Gera as listas de palavras do TERMO e as coloca no final do termo.asm.

Uso:
    python3 gera_listas.py termo.asm FrequencyWords/content/2018/pt_br/pt_br_50k.txt dictionaries/pt_BR/pt_BR

Fontes usadas:
  - Frequencia das palavras: https://github.com/hermitdave/FrequencyWords (pt_br_50k.txt)
  - Dicionario ortografico pt_BR do LibreOffice: https://github.com/LibreOffice/dictionaries
  - pip install spylls   (le o dicionario Hunspell em Python)

Regras:
  - Dicionario (tentativas aceitas): palavras da lista de frequencia que o
    corretor pt_BR aceita e que tem 5 letras depois de tirar acentos.
  - Respostas (podem ser sorteadas): as 500 mais frequentes que sao verbetes
    do dicionario (forma "de dicionario"), sem plurais, nomes proprios,
    palavroes, estrangeirismos e palavras gramaticais (lista NAO_SORTEAR).
"""
import random
import re
import sys
import unicodedata

from spylls.hunspell import Dictionary

MARCADOR = ';======================================================================\n;   LISTAS DE PALAVRAS'

NAO_SORTEAR = set("""
MINHA ENTAO SOBRE MESMO ASSIM AINDA DISSO NOSSO ALGUM DAQUI NISSO NESTE DESSE NESSE AONDE PELOS
DESTE DISTO NISTO SENAO POREM ALIAS INVES VOSSO IAMOS FACTO OUTRO MUITO ESTAR HAVER HENRY MARIA
DIANA ERICA SOFIA IRENE JORGE ROMEU JUDAS ADELE PETRA CHICO LEILA MAGDA CESAR ANGEL WEBER APOLO
GRAAL TESLA MORSE NOBEL CURRY MIAMI CAIRO CONGO SUDAO CHILE MARTE JAPAO MERDA FODER MIJAR TESAO
CAGAR PORNO VIADO VEADO GOZAR CHUPA SEMEN NEGAO NEGRO PIRAR SAFAR BOBAO CUECA SUTIA JUDIA JUDEU
INDIO HINDU LIGHT ROUND CRACK BLUES SHORT MOUSE BREAK FLASH DRIVE SKATE SPRAY LOBBY HOBBY COLOR
QUALE WATTS SUPER MAJOR BACON SUSHI ROUGE QUARK CHILI JEANS LASER NINJA AUDIO TURNE DUBLE AMPLO
MAMAE TCHAU OTIMO SERIO DURAO APAGA LADRA MANOS CLONE CHALE GAMBA XAMPU PAREO OXALA AFORA QUILO
PONEI FEZES DANAR GABAR SECAO MERCE METER MOTEL NUDEZ OBITO MACHO ALIBI TORAX UTERO PESTE CAGAR
""".split())
PLURAIS_OK = set("TENIS VIRUS LAPIS BONUS ONIBUS".split())


def sem_acento(palavra):
    p = unicodedata.normalize('NFD', palavra)
    return ''.join(c for c in p if unicodedata.category(c) != 'Mn').upper()


def main(asm, freq_txt, dic_base):
    hun = Dictionary.from_files(dic_base)
    verbetes = {l.strip().split('/')[0] for l in open(dic_base + '.dic', encoding='utf-8', errors='replace')}

    aceitas, respostas, vistas = [], [], set()
    for linha in open(freq_txt, encoding='utf-8'):
        palavra, _ = linha.split()
        if not re.fullmatch(r'[a-záàâãéêíóôõúüç]+', palavra):
            continue
        n = sem_acento(palavra)
        if not re.fullmatch('[A-Z]{5}', n) or n in vistas or not hun.lookup(palavra):
            continue
        vistas.add(n)
        aceitas.append(n)
        if palavra in verbetes and n not in NAO_SORTEAR and (not n.endswith('S') or n in PLURAIS_OK):
            respostas.append(n)

    respostas = respostas[:500]
    dicionario = sorted(set(aceitas) | set(respostas))
    random.seed(2026)
    random.shuffle(respostas)

    L = [MARCADOR + ' (geradas por ferramentas/gera_listas.py - sem acentos)',
         ';======================================================================',
         ";   Cada palavra = 5 letras + '\\0' = 6 posicoes de memoria. Por isso a",
         ';   palavra de indice i de uma lista comeca em  (inicio da lista) + 6*i.',
         ';   Os acentos foram tirados (ex.: aviao, com til no segundo a, vira AVIAO)',
         ';   porque o charmap do processador so\' tem os caracteres ASCII.',
         ';',
         ';   Respostas: palavras que podem ser SORTEADAS. Sao as mais frequentes',
         ';     do portugues que sao verbetes do dicionario (sem plurais, nomes',
         ';     proprios, estrangeirismos, palavroes e palavras gramaticais).',
         ';     Estao embaralhadas, para o sorteio nao favorecer nenhum grupo.',
         ';   Dicionario: palavras ACEITAS como tentativa (inclui as Respostas',
         ';     e formas como plurais e verbos conjugados), em ordem alfabetica.',
         ';',
         ';   Fontes: lista de frequencia FrequencyWords (pt_br_50k) +',
         ';           corretor ortografico pt_BR do LibreOffice.',
         ';======================================================================',
         'NRespostas  : var #1                ; quantas palavras podem ser sorteadas',
         f'static NRespostas + #0, #{len(respostas)}',
         'NDicionario : var #1                ; quantas palavras sao aceitas',
         f'static NDicionario + #0, #{len(dicionario)}', '',
         f'; ---- Respostas: {len(respostas)} palavras comuns que podem ser sorteadas ----',
         'Respostas :'] + [f'string "{w}"' for w in respostas] + ['',
         f'; ---- Dicionario: {len(dicionario)} palavras aceitas como tentativa (ordem alfabetica) ----',
         'Dicionario :'] + [f'string "{w}"' for w in dicionario]

    codigo = open(asm, encoding='utf-8').read().split(MARCADOR)[0].rstrip('\n')
    open(asm, 'w', encoding='utf-8').write(codigo + '\n\n' + '\n'.join(L) + '\n')
    print(f'{len(respostas)} respostas, {len(dicionario)} palavras no dicionario')


if __name__ == '__main__':
    main(*sys.argv[1:4])
