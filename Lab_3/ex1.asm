format ELF64

public _start
public print_int

SYS_WRITE = 1
SYS_EXIT  = 60
STDOUT    = 1

section '.bss' writeable
    buffer rb 32

section '.text' executable

_start:
    pop rax

    cmp rax, 2
    jl exit

    pop rdi
    pop rdi

    xor rax, rax
    mov al, byte [rdi]
    call print_int

exit:
    mov rax, SYS_EXIT
    xor rdi, rdi
    syscall


print_int:
    mov rsi, buffer + 31
    mov byte [rsi], 10
    mov rcx, 1
    mov rbx, 10

.num:
    xor rdx, rdx
    div rbx

    add dl, '0'

    dec rsi
    mov [rsi], dl

    inc rcx

    cmp rax, 0
    jnz .num

    mov rax, SYS_WRITE
    mov rdi, STDOUT
    mov rdx, rcx
    syscall

    ret
