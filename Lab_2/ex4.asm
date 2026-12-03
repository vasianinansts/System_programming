format ELF64

public _start

section ".data" writeable
    n = 4253155976
    buf rb 20
    nl db 10

section ".text" executable

_start:
    mov rax, n
    mov rcx, 10
    xor r8, r8

sum: ; получаем цифры числа и складываем их
    xor rdx, rdx
    div rcx ; делим число на 10: RAX = частное, RDX = остаток (очередная цифра)

    add r8, rdx ; добавляем полученную цифру к сумме
    test rax, rax ; проверяем, осталось ли ещё число
    jnz sum ; если частное не равно 0, продолжаем деление

    mov rax, r8
    mov rsi, nl

digit:   ; переводим сумму из числа в последовательность символов
    xor rdx, rdx
    div rcx ; делим сумму на 10:
    add dl, '0' ; превращаем цифру в её ASCII-символ
    dec rsi ; сдвигаемся на одну позицию назад в буфере
    mov [rsi], dl ; записываем символ цифры в буфер
    test rax, rax ; проверяем, остались ли ещё цифры
    jnz digit ; если да, продолжаем

    mov rdx, nl + 1 ; получаем конец строки (после '\n')
    sub rdx, rsi ; вычисляем количество символов для вывода

    mov rax, 1
    mov rdi, 1
    syscall

    mov rax, 60
    xor rdi, rdi
    syscall
