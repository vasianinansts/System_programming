format ELF64
public _start

section ".data" writeable
    err_args db "Error: invalid argument", 10
    err_len = $ - err_args

section ".bss" writeable
    output rb 32

section ".text" executable

_start:
    ; Проверяем наличие аргумента
    mov rax, [rsp]
    cmp rax, 2
    jl error_args

    ; Преобразуем аргумент в число
    mov rsi, [rsp + 16]
    xor r8, r8

parse:
    movzx rax, byte [rsi]
    test al, al
    jz parsed

    sub al, '0'
    imul r8, 10
    movzx rax, al
    add r8, rax

    inc rsi
    jmp parse

parsed:
    ; Проверяем, что число нечётное
    test r8, 1
    jz error_args

    ; Суммируем нечётные числа от 1 до r8
    mov r9, 1
    xor r10, r10

sum_loop:
    cmp r9, r8
    ja finish_sum

    add r10, r9
    add r9, 2
    jmp sum_loop

finish_sum:
    ; Преобразуем сумму в строку
    mov rax, r10
    lea rdi, [output + 31]
    mov byte [rdi], 10
    mov r11, rdi

convert:
    dec rdi
    xor rdx, rdx
    mov rbx, 10
    div rbx

    add dl, '0'
    mov [rdi], dl

    test rax, rax
    jnz convert

    ; Выводим результат
    mov rsi, rdi
    mov rdx, r11
    sub rdx, rdi
    inc rdx

    mov rax, 1
    mov rdi, 1
    syscall

    ; Завершаем программу
    mov rax, 60
    xor rdi, rdi
    syscall

error_args:
    ; Выводим сообщение об ошибке
    mov rax, 1
    mov rdi, 2
    mov rsi, err_args
    mov rdx, err_len
    syscall

    mov rax, 60
    mov rdi, 1
    syscall
