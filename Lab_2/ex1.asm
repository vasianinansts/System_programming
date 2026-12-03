format ELF64

public _start

section '.data' writeable
    msg db 'yYVdeqpJSTVCbxBwsYMjXQOOKujAPLMXdJMFKy', 10
    msg_len = $ - msg

section '.text' executable
_start:
    mov rsi, msg
    mov rdi, msg + msg_len - 2

reverse_loop:
    cmp rsi, rdi ; сравниваем девый и правый указатели
    jge print_result ; если указатели поменялись местами, то печатаем результат

    mov al, [rsi] ; меняем символы местами
    mov bl, [rdi]
    mov [rsi], bl
    mov [rdi], al

    inc rsi ; смещаем левый указатель вправо, а правый влево
    dec rdi
    jmp reverse_loop

print_result:
    mov rax, 1
    mov rdi, 1
    mov rsi, msg
    mov rdx, msg_len
    syscall

    mov rax, 60
    xor rdi, rdi
    syscall
