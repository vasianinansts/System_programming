
format ELF64
public _start

section ".data" writeable
    set_prompt db "Установите пароль: "
    set_prompt_len = $ - set_prompt

    prompt db "Пароль: "
    prompt_len = $ - prompt

    wrong_msg db "Неверный пароль", 10
    wrong_len = $ - wrong_msg

    success_msg db "Вошли", 10
    success_len = $ - success_msg

    fail_msg db "Неудача", 10
    fail_len = $ - fail_msg

section ".bss" writeable
    password_buf rb 64
    input rb 64

section ".text" executable

_start:
set_password:
    mov rax, 1
    mov rdi, 1
    mov rsi, set_prompt
    mov rdx, set_prompt_len
    syscall

    xor rax, rax
    xor rdi, rdi
    mov rsi, password_buf
    mov rdx, 64
    syscall

    mov r10, rax

    test r10, r10
    jz set_password

    cmp byte [password_buf + r10 - 1], 10
    jne password_ready
    dec r10

password_ready:
    test r10, r10
    jz set_password

    mov r8, 5

attempt:
    mov rax, 1
    mov rdi, 1
    mov rsi, prompt
    mov rdx, prompt_len
    syscall

    xor rax, rax
    xor rdi, rdi
    mov rsi, input
    mov rdx, 64
    syscall

    mov r9, rax

    test r9, r9
    jz wrong

    cmp byte [input + r9 - 1], 10
    jne compare_password
    dec r9

compare_password:
    cmp r9, r10
    jne wrong

    xor rcx, rcx
.loop:
    cmp rcx, r10
    je  ok

    mov al, [input + rcx]
    cmp al, [password_buf + rcx]
    jne wrong

    inc rcx
    jmp .loop

ok:
    mov rax, 1
    mov rdi, 1
    mov rsi, success_msg
    mov rdx, success_len
    syscall
    jmp exit_program

wrong:
    mov rax, 1
    mov rdi, 1
    mov rsi, wrong_msg
    mov rdx, wrong_len
    syscall

    dec r8
    jnz attempt

    mov rax, 1
    mov rdi, 1
    mov rsi, fail_msg
    mov rdx, fail_len
    syscall

exit_program:
    mov rax, 60
    xor rdi, rdi
    syscall
