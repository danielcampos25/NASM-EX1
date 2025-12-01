
# Documentação explicativa: Loop tipo “for” usando macro em NASM

## **O que este código faz?**

Este programa NASM para Linux 64 bits:
- **Define uma macro** chamada `FOR_EACH` que simula um laço `for` da linguagem C.
- **Utiliza esta macro** para somar todos os valores de 0 a 9 (inclusive) e armazena o resultado em `rax`.
- **Finaliza o programa** retornando o valor calculado como código de saída do processo Linux.

## **Resumo das funções de cada parte**

### 1. **Definição da Macro (`FOR_EACH`)**

```nasm
%macro FOR_EACH 5
    mov %1, %2
%%loop_start:
    cmp %1, %3
    jge %%loop_end
    %5
    add %1, %4
    jmp %%loop_start
%%loop_end:
%endmacro
```

#### **Explicando cada elemento:**
- `%macro FOR_EACH 5`  
  Define uma macro chamada `FOR_EACH` que espera 5 parâmetros.[3]
- `mov %1, %2`  
  Inicializa um registrador índice (%1) com o valor inicial (%2).
- `%%loop_start:` / `%%loop_end:`  
  Define rótulos locais exclusivos a cada chamada, evitando conflito de nomes se você usar a macro várias vezes.
- `cmp %1, %3`  
  Compara o índice atual com o valor final escolhido (%3).
- `jge %%loop_end`  
  Se o índice chegou ao fim (maior ou igual ao valor final), sai do laço.
- `%5`  
  O quinto parâmetro: **corpo do loop**, ou seja, o código que você quer executar a cada iteração.
- `add %1, %4`  
  Incrementa (ou decrementa) o índice conforme o valor do quarto parâmetro.
- `jmp %%loop_start`  
  Repete o ciclo até que a condição termine.

> **Nota didática**:  
> Macros em NASM são instruções do pré-processador, expandidas *antes* do código ser montado em binário. O uso dos sinais `%1`, `%2`, etc., referencia os argumentos passados na chamada.[3]
> Os rótulos com `%%` são locais à macro — isso significa que cada expansão é independente das demais, um recurso fundamental em código modular com macros multifuncionais.[3]

***

### 2. **Seção principal do código**

```nasm
section .text
global _start

_start:
    xor rax, rax

    FOR_EACH rcx, 0, 10, 1, { add rax, rcx }

    mov rdi, rax
    mov rax, 60
    syscall
```

#### **Explicando as linhas:**
- `section .text`  
  Informa ao montador que começa a seção de código executável do programa.
- `global _start`  
  Torna o rótulo `_start` visível ao linker, definindo o ponto de entrada da aplicação.
- `_start:`  
  Marca o início da execução do código.

- `xor rax, rax`  
  Coloca o valor zero no registrador `rax`. Isso é comumente usado para zerar de forma eficiente — aqui, ele será o acumulador da soma.

- `FOR_EACH rcx, 0, 10, 1, { add rax, rcx }`  
  **Chama a macro.**  
  Em português:  
  > “Para (registrador `rcx`) de 0 até 10 (não-inclusivo, `<`), incrementando de 1 em 1, execute o seguinte corpo: `add rax, rcx`”.  
  A macro irá expandir internamente em instruções assembler comuns.[3]

- `mov rdi, rax`  
  Move o resultado acumulado (a soma) para o registrador de argumento da syscall de saída (`exit` espera o valor em `rdi`).

- `mov rax, 60`  
  Define o código do serviço de sistema (`60` é `exit` em Linux x86-64).

- `syscall`  
  Executa a chamada de sistema, encerrando o programa e passando como código de retorno o valor calculado.[6]

***

## **Como o loop funciona?**
1. Inicializa `rcx = 0`.
2. Compara: `rcx < 10`?  
   - Se sim: executa `add rax, rcx` (acumula o índice no total), incrementa `rcx` e repete.
   - Se não: sai do loop (vai para o rótulo de fim).
3. Ao final, `rax` conterá a soma de 0+1+...+9 = **45**.

***

## **Como funciona a macro, tecnicamente?**
- O NASM expande o código do macro sempre que encontra uma chamada dele, substituindo todos os parâmetros (`%n`) pelo que foi passado na chamada.[3]
- **Corpo múltiplo**: passando `{ ... }` como parâmetro, você pode inserir **várias instruções** dentro do loop.
- **Escopo dos rótulos**: usando `%%` nos rótulos, evita conflitos mesmo se vários loops existirem em um mesmo arquivo.[3]

***


