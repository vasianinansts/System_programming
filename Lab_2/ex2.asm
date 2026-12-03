format ELF64

public _start

section ".data" writeable
    n = 91
    buffer db n dup ("*")
    newline db 10
    m = 13
    k = 7

section ".text" executable

loop_K:
    mov rax, 1 ; выводим m символов *
    mov rdi, 1
    mov rsi, buffer
    mov rdx, m
    syscall

    mov rax, 1 ; выводим символ переноса строки
    mov rdi, 1
    mov rsi, newline
    mov rdx, 1
    syscall

    inc r8 ; увеличиваем счетчик количества выведенных строк и если надо возвращаемся в начало цикла
    cmp r8, k
    jl loop_K

    mov rax, 60
    xor rdi, rdi
    syscall

_start:
    mov r8, 0
    jmp loop_K
