; ================================================
; Macro FOR - versão 3 (corrigida)
; - Usa PILHA DE CONTEXTO (NASM): %push / %pop / %$label
; - Usa PILHA DE EXECUÇÃO (CPU): push / pop no registrador índice
; - rax é usado como acumulador visível, NÃO é restaurado.
;   Resultado: rax = 100 + soma(0..9) = 145
; ================================================

section .text
global _start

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

    ; 2) PILHA DE EXECUÇÃO (CPU) - salva apenas o índice original
    push %1                    ; salva valor original do índice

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
    pop %1                     ; restaura índice original

    ; 6) fecha PILHA DE CONTEXTO (pré-processador NASM)
    %pop                       ; fecha o contexto for_ctx
%endmacro

; --------------------------------
; Código principal
; --------------------------------
_start:
    mov rax, 100               ; rax começa em 100 (valor base)

    ; FOR (rcx = 0; rcx < 10; rcx += 1)
    FOR rcx, 0, 10, 1
        add rax, rcx           ; corpo do laço: rax += rcx
    ENDFOR rcx, 1

    ; Agora:
    ; - soma(0..9) = 45
    ; - rax = 100 + 45 = 145
    ; - rcx voltou ao valor que tinha antes do FOR (preservado pela pilha)

    mov rdi, rax               ; exit(rdi)
    mov rax, 60                ; syscall: exit
    syscall
