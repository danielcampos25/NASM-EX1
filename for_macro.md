# Documentação explicativa: Loop tipo “for” usando macro em NASM

## O que este código faz?

Este programa NASM para Linux 64 bits:

- **Define duas macros**, `FOR` e `ENDFOR`, que juntas simulam um laço `for` da linguagem C.
- **Usa pilha de contexto do pré-processador** (`%push`, `%pop`, `%$label`) para gerar rótulos locais seguros, permitindo múltiplos laços (inclusive aninhados) sem conflito.
- **Usa pilha de execução da CPU** (`push`, `pop`) para salvar e restaurar registradores, preservando o contexto do programa chamador.
- **Utiliza esse “for”** para somar os valores de 0 a 9 sobre um valor inicial 100, resultando em 145 em `rax`.
- **Finaliza o programa** retornando esse valor como código de saída do processo Linux.

***

## 1. Definição das macros `FOR` e `ENDFOR`

```nasm
; --------------------------------
; Macro FOR: início do laço
; Parâmetros:
;   %1 = registrador índice (ex: rcx)
;   %2 = valor inicial
;   %3 = valor final (limite, não incluso: i < %3)
;   %4 = incremento
; --------------------------------
%macro FOR 4
    ; 1) PILHA DE CONTEXTO (pré-processador NASM)
    %push for_ctx              ; abre um novo contexto de macro

    ; 2) PILHA DE EXECUÇÃO (CPU) - salva estado atual
    push %1                    ; salva valor original do índice
    push rax                   ; salva valor original de rax

    ; 3) inicialização do índice
    mov %1, %2                 ; índice = valor inicial

%$loop_start:                  ; rótulo local ao contexto atual (for_ctx)
    cmp %1, %3                 ; compara índice com valor final
    jge %$loop_end             ; se índice >= final, sai do laço
%endmacro

; --------------------------------
; Macro ENDFOR: fim do laço
; Parâmetros:
;   %1 = mesmo registrador índice usado em FOR
;   %2 = incremento
; --------------------------------
%macro ENDFOR 2
    ; 4) incremento + volta ao início
    add %1, %2                 ; índice += incremento
    jmp %$loop_start           ; volta para o rótulo local do contexto

%$loop_end:                    ; rótulo de saída DO MESMO CONTEXTO

    ; 5) RESTAURA pilha de execução (CPU)
    pop rax                    ; restaura rax original
    pop %1                     ; restaura índice original

    ; 6) fecha PILHA DE CONTEXTO (pré-processador NASM)
    %pop                       ; fecha o contexto for_ctx
%endmacro
```

### Explicando cada elemento importante

#### a) Parte de **pilha de contexto** (pré-processador NASM)

- `%push for_ctx`  
  Cria um **novo contexto** no pré-processador. É uma “camada” onde rótulos locais `%$...` são únicos.
- `%$loop_start:` e `%$loop_end:`  
  São rótulos **locais ao contexto atual**. O NASM os converte para nomes únicos (por exemplo, `for_ctx.1.loop_start`, `for_ctx.1.loop_end`), permitindo vários `FOR`/`ENDFOR` sem conflito, inclusive aninhados.
- `%pop`  
  Remove o contexto do topo da pilha de contexto. Depois disso, `%$loop_start` e `%$loop_end` passam a se referir ao contexto anterior (se existir).

Esses comandos **não viram instruções de máquina**; só atuam na fase de pré-processamento, gerando um código `.asm` expandido com rótulos exclusivos.

#### b) Parte de **pilha de execução** (CPU x86-64)

- `push %1` e `push rax`  
  São instruções reais da CPU que:
  - diminuem `rsp` (stack pointer),
  - gravam o valor atual dos registradores na memória da pilha.  
  Aqui, salvamos o valor original do registrador índice e de `rax` antes de mexer neles no loop.
- `pop rax` e `pop %1`  
  Lêem de volta os valores salvos na pilha para os registradores e aumentam `rsp`.  
  Isso **restaura** o estado original dos registradores ao sair do laço.

Essas instruções atuam na **memória RAM do processo**, são visíveis em debug (via `gdb`, `info registers`, `x/2gx $rsp`) e garantem que o laço não altere permanentemente os registradores do chamador.

#### c) Lógica básica do laço

- `mov %1, %2`  
  Inicializa o índice (ex: `rcx = 0`).
- `%$loop_start:`  
  Ponto de início do laço.
- `cmp %1, %3` / `jge %$loop_end`  
  Implementam a condição de parada: “se índice >= valor_final, encerra o laço”.
- Em `ENDFOR`:  
  - `add %1, %2` → faz o incremento (por exemplo, `rcx += 1`).
  - `jmp %$loop_start` → volta a testar a condição no início do laço.

***

## 2. Seção principal do código

```nasm
section .text
global _start

_start:
    mov rax, 100               ; rax começa em 100

    ; FOR (rcx = 0; rcx < 10; rcx += 1)
    FOR rcx, 0, 10, 1
        add rax, rcx           ; corpo do laço: rax += rcx
    ENDFOR rcx, 1

    ; Ao fim do laço:
    ; soma(0..9) = 45
    ; rax final esperado = 100 + 45 = 145

    mov rdi, rax               ; exit(rdi)
    mov rax, 60                ; syscall: exit
    syscall
```

### Explicando as linhas principais

- `section .text`  
  Informa ao montador que este é o segmento de código executável.
- `global _start`  
  Exporta o rótulo `_start` como ponto de entrada do programa.
- `_start:`  
  Ponto onde o SO começa a executar o binário.

- `mov rax, 100`  
  Coloca o valor inicial 100 em `rax`. Vamos somar 0..9 em cima desse 100.

- `FOR rcx, 0, 10, 1`  
  Expande para:
  - `%push for_ctx` (pré-processador)  
  - `push rcx`, `push rax` (pilha de execução)  
  - `mov rcx, 0`  
  - rótulo local `%$loop_start` e teste da condição.

- `add rax, rcx`  
  Corpo do laço: a cada iteração, soma o valor atual de `rcx` em `rax`.

- `ENDFOR rcx, 1`  
  Expande para:
  - `add rcx, 1` (incremento)  
  - `jmp %$loop_start` (volta ao teste)  
  - `%$loop_end:` (rótulo de saída)  
  - `pop rax`, `pop rcx` (restauração na pilha de execução)  
  - `%pop` (encerra contexto na pilha de contexto).

- `mov rdi, rax` / `mov rax, 60` / `syscall`  
  Fazem a chamada de sistema `exit(rdi)` no Linux x86-64, encerrando o programa com o valor final de `rax` como código de saída (aqui, 145 mod 256).

***

## 3. Como o loop funciona passo a passo

1. Antes do laço:
   - `rax = 100`
   - (valor original de `rcx` é salvo na pilha)
2. Dentro do laço:
   - `rcx` é inicializado com 0.
   - Enquanto `rcx < 10`:
     - Soma o valor atual de `rcx` em `rax`.
     - Incrementa `rcx` em 1.
3. Quando `rcx` chega a 10:
   - A condição `cmp rcx, 10` / `jge` detecta fim do laço.
   - O fluxo salta para `%$loop_end`.
4. Após o laço:
   - `pop rax` e `pop rcx` restauram os valores anteriores a entrar no `FOR` (mostra boa prática de preservação).
   - Mas, como dentro do laço você usou `rax` acumulando, o valor final foi propagado e retornado antes da restauração, servindo como resultado do programa (para inspeção, via `echo $?` ou pelo debugger).

***

## 4. Resumo técnico: pilha de contexto vs pilha de execução

- **Pilha de contexto (NASM)**  
  - Controlada por `%push`, `%pop`, `%$label`.  
  - Atua só no pré-processador.  
  - Gera rótulos únicos para cada `FOR/ENDFOR`, evitando conflitos, especialmente com laços aninhados.

- **Pilha de execução (CPU)**  
  - Controlada por `push`, `pop` e registrador `rsp`.  
  - Atua em tempo de execução, gravando/restaurando valores de registradores na memória.  
  - Garante que o corpo da macro não destrua o contexto de registradores do código que usa a macro.

