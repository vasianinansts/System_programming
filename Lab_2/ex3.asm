format ELF64

public _start

section ".data" writeable
    n = 105
    buffer db n dup ("*")
    newline db 10


section ".text" executable

; считать выведенные строки будем с еденицы, тогда в первой строке надо вывести 1 символ, во второй - 2 и т.д.
; то есть в n-ой строке надо вывести n символовб.

_start:
    mov R8, 1; счетчик выведенных строк
    mov R9, n; количество символов которые ещё не напечатанны
    _loop:
        mov rax, 1
        mov rdi, 1
        mov rsi, buffer
        mov rdx, R8
        syscall

        call end_line

        sub R9, R8

        inc R8
        cmp R8, R9
        jle _loop

    cmp R9,0 ; если после цикла остались не напечатанные символы, то печатаем их
    je exit

    mov rax, 1
    mov rdi, 1
    mov rsi, buffer
    mov rdx, R9
    syscall

    call end_line
    jmp exit

end_line: ; функция для вывода символа конца строки
    mov rax, 1
    mov rdi, 1
    mov rsi, newline
    mov rdx, 1
    syscall
    ret

exit:
    mov rax, 60
    xor rdi,rdi
    syscall
