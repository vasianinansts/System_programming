format ELF64

public _start

section '.bss' writeable
    buffer rb 32

section '.text' executable

_start:
    pop rax

    cmp rax, 4
    jl exit

    ; Получаем a
    pop rdi          ; argv[0]
    pop rdi          ; argv[1] = a
    call pairs_int
    mov r8, rax      ; R8 = a

    ; Получаем b
    pop rdi          ; argv[2] = b
    call pairs_int
    mov r9, rax      ; R9 = b

    ; Получаем c
    pop rdi          ; argv[3] = c
    call pairs_int
    mov r10, rax     ; R10 = c

    ; Проверяем деление на ноль
    cmp r9, 0
    je exit

    cmp r10, 0
    je exit

    ; Вычисляем: (((((a / b) - a) + c) / c) * b)

    ; t1 = a / b
    mov rax, r8
    cqo
    idiv r9
    ; Теперь RAX = a / b

    ; t2 = t1 - a
    sub rax, r8

    ; t3 = t2 + c
    add rax, r10

    ; t4 = t3 / c
    cqo
    idiv r10

    ; result = t4 * b
    imul r9

    call print_int

exit:
    mov rax, 60
    xor rdi, rdi
    syscall

; pairs_int преобразует строку в целое число
pairs_int:
    xor rax, rax
    xor rdx, rdx
    xor rcx, rcx

    cmp byte [rdi], '-'
    jne .loop
    mov rcx, 1
    inc rdi

.loop:
    mov dl, byte [rdi]
    cmp dl, 0
    je .done
    sub dl, '0'
    imul rax, 10
    add rax, rdx
    inc rdi

    jmp .loop

.done:
    cmp rcx, 0
    jz .ret
    neg rax    
.ret:
    ret

; print_int выводит число на экран
print_int:
    mov rbx, 10
    mov rsi, buffer + 31
    mov byte [rsi], 10
    mov rcx, 1

    ; Проверяем знак
    xor r8, r8
    test rax, rax
    jns .num

    ; Если число отрицательное
    neg rax
    mov r8, 1


.num:
    xor rdx, rdx
    div rbx
    add dl, '0'
    dec rsi
    mov [rsi], dl
    inc rcx
    cmp rax, 0
    jnz .num

    ; Если число было отрицательным
    cmp r8, 0
    jz .print
    dec rsi
    mov byte [rsi], '-'

    inc rcx

.print:
    mov rax, 1
    mov rdi, 1
    mov rdx, rcx
    syscall

    ret
