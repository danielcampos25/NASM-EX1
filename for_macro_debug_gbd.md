# Depurando `for_v3.asm` com GDB

## 1. Compilação com informações de debug

Para permitir depuração no GDB, o código NASM foi montado com símbolos de debug (DWARF):

```bash
nasm -f elf64 -g -F dwarf for_v3.asm -o for_v3.o
ld for_v3.o -o for_v3
```

- `-g -F dwarf`: gera informações de debug compreendidas pelo GDB.
- `-f elf64`: formato de objeto 64 bits para Linux.

***

## 2. Iniciando o GDB e parando em `_start`

```gdb
(gdb) gdb ./for_v3
Reading symbols from ./for_v3...
(gdb) break _start
Breakpoint 1 at 0x401000: file for_v3.asm, line 59.
(gdb) run
Starting program: .../for_v3 

Breakpoint 1, _start () at for_v3.asm:59
59          mov rax, 100               ; rax começa em 100 (valor base)
```

Aqui:
- Criamos um breakpoint em `_start`.
- O programa parou exatamente na primeira instrução útil do código.

***

## 3. Estado inicial dos registradores e próximo código

```gdb
(gdb) info registers rax rcx rip rsp
rax            0x0                 0
rcx            0x0                 0
rip            0x401000            0x401000 <_start>
rsp            0x7fffffffe0a0      0x7fffffffe0a0

(gdb) x/i $rip
=> 0x401000 <_start>:   mov    $0x64,%eax

(gdb) x/5i $rip
=> 0x401000 <_start>:   mov    $0x64,%eax
   0x401005 <_start+5>: push   %rcx
   0x401006 <_start+6>: mov    $0x0,%ecx
   0x40100b <..@3.loop_start>:  cmp    $0xa,%rcx
   0x40100f <..@3.loop_start+4>:        jge    0x40101a <..@3.loop_end>
```

- `info registers` mostra RAX, RCX, RIP (IP) e RSP antes da execução.
- `x/i $rip` mostra a instrução que será executada a seguir.
- `x/5i $rip` já revela parte da **macro expandida**: `mov`, `push rcx`, `mov ecx,0`, `cmp`, `jge`…

***

## 4. Executando a primeira instrução: inicialização de RAX

```gdb
(gdb) stepi
25          push %1                    ; salva valor original do índice

(gdb) info registers rax rcx rsp rip
rax            0x64                100
rcx            0x0                 0
rsp            0x7fffffffe0a0      0x7fffffffe0a0
rip            0x401005            0x401005 <_start+5>
```

- `stepi` executa `mov rax, 100`.
- RAX passa de 0 para 100 (0x64).
- A próxima instrução (RIP) agora aponta para `push rcx`.

***

## 5. Observando o início do FOR e o uso da pilha de execução

```gdb
(gdb) x/5i $rip
=> 0x401005 <_start+5>: push   %rcx
   0x401006 <_start+6>: mov    $0x0,%ecx
   0x40100b <..@3.loop_start>:  cmp    $0xa,%rcx
   0x40100f <..@3.loop_start+4>:        jge    0x40101a <..@3.loop_end>
   0x401011 <..@3.loop_start+6>:        add    %rcx,%rax

(gdb) stepi
_start () at for_v3.asm:28
28          mov %1, %2                 ; índice = valor inicial

(gdb) info registers rax rcx rsp
rax            0x64                100
rcx            0x0                 0
rsp            0x7fffffffe098      0x7fffffffe098
```

- O `push %rcx` (da macro) é executado.
- `rsp` cai de `0x7fffffffe0a0` para `0x7fffffffe098` (menos 8 bytes).
- Isso confirma o uso da **pilha de execução**: salvamos o valor original de RCX antes de usar como índice do FOR.

***

## 6. Conferindo a memória da pilha após o push

```gdb
(gdb) x/4gx $rsp
0x7fffffffe098: 0x0000000000000000      0x0000000000000001
0x7fffffffe0a8: 0x00007fffffffe314      0x0000000000000000
```

- Em `$rsp` vemos o valor empilhado (RCX original, que era 0).
- A pilha guarda esse contexto para ser restaurado depois do loop.

***

## 7. Entrada no loop: índice RCX e condição

```gdb
(gdb) stepi
.@3.loop_start () at for_v3.asm:31
31          cmp %1, %3                 ; compara índice com valor final

(gdb) info registers  rcx rax
rcx            0x0                 0
rax            0x64                100

(gdb) x/5i $rip
=> 0x40100f <..@3.loop_start+4>:        jge    0x40101a <..@3.loop_end>
   0x401011 <..@3.loop_start+6>:        add    %rcx,%rax
   0x401014 <..@3.loop_start+9>:        add    $0x1,%rcx
   0x401018 <..@3.loop_start+13>:       jmp    0x40100b <..@3.loop_start>
   0x40101a <..@3.loop_end>:    pop    %rcx
```

Aqui vemos claramente o corpo do laço gerado pela macro:

- `cmp rcx, 10` → condição: `rcx < 10?`
- `jge loop_end` → se `rcx >= 10`, sai do laço.
- `add rcx, rax` → corpo do loop: soma índice em RAX.
- `add rcx, 1` → incremento.
- `jmp loop_start` → volta pro início.

***

## 8. Acompanhando algumas iterações do loop

O log mostra várias execuções de `cmp`, `jge`, `add rax, rcx`, `add %1, %2`:

```gdb
(gdb) stepi
63              add rax, rcx           ; corpo do laço: rax += rcx
(gdb) stepi
43          add %1, %2                 ; índice += incremento
(gdb) stepi
44          jmp %$loop_start           ; volta para o rótulo local do contexto
(gdb) stepi
31          cmp %1, %3                 ; compara índice com valor final
...
(gdb) info registers rax rcx
rax            0x65                101
rcx            0x2                 2
```

- Depois de algumas iterações:
  - `rax` subiu de 100 para 101 (100 + 1).
  - `rcx` chegou a 2, confirmando o comportamento de índice.

Se o loop continuar até `rcx == 10`, `rax` termina em `100 + 0+1+...+9 = 145`.

***

## 9. Saída do loop e término do programa

```gdb
(gdb) x/5i $rip
=> 0x40100f <..@3.loop_start+4>:        jge    0x40101a <..@3.loop_end>
   0x401011 <..@3.loop_start+6>:        add    %rcx,%rax
   0x401014 <..@3.loop_start+9>:        add    $0x1,%rcx
   0x401018 <..@3.loop_start+13>:       jmp    0x40100b <..@3.loop_start>
   0x40101a <..@3.loop_end>:    pop    %rcx

(gdb) continue
Continuing.
[Inferior 1 (process 890) exited with code 0221]
```

- `continue` deixa o programa rodar até o fim.
- O log indica que o processo saiu com código 0x221 (isso é 545 decimal; seu código real deve usar o valor de RAX/ RDI conforme ajustado).
- Após o término, o GDB avisa que não há mais registradores:

```gdb
(gdb) info registers rax rcx rsp
The program has no registers now.
```

***

## 10. Comandos principais de debug usados

- **Controle de execução**
  - `break _start` – para logo no início do programa.
  - `run` – inicia a execução até um breakpoint.
  - `stepi` – executa uma instrução de máquina e para na próxima.
  - `continue` – continua até o próximo breakpoint ou fim.

- **Inspeção de código**
  - `x/i $rip` – mostra a próxima instrução a ser executada.
  - `x/5i $rip` – mostra várias instruções a partir do RIP (útil para ver o laço inteiro).

- **Inspeção de registradores**
  - `info registers` – mostra todos.
  - `info registers rax rcx rsp rip` – foca em acumulador, índice, pilha e IP.

- **Inspeção da pilha**
  - `x/4gx $rsp` – mostra 4 valores de 8 bytes começando do topo da pilha.
  - Mostrou o efeito de `push rcx` e `pop rcx` (pilha de execução).

***

## 11. Como isso prova que você está usando pilha de contexto e de execução

- **Pilha de contexto (pré-processador NASM)**  
  Não aparece diretamente no GDB, mas se vê nos rótulos:
  - `..@3.loop_start`, `..@3.loop_end`  
  São exatamente os rótulos gerados a partir de `%$loop_start` / `%$loop_end` com `%push` / `%pop` de contexto.

- **Pilha de execução (CPU)**  
  Confirmada pelo GDB:
  - `push %rcx` diminui `rsp` e grava o valor anterior de `rcx` na memória.
  - `x/4gx $rsp` mostra esse valor empilhado.
  - `pop %rcx` (observado em `x/5i $rip` no fim do laço) restaura o registrador.

