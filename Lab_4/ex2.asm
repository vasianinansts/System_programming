
format ELF64
public _start
public parse_int
public print_int.num
section ".data" writeable
    prompt db "Enter n: "
    prompt_len = $ - prompt
    result_msg db "S = "
    result_len = $ - result_msg

section ".bss" writeable
    input rb 64
    output rb 64

section ".text" executable

_start:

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

    mov rsi, input
    call parse_int
    mov r8, rax

    xor r10, r10
    mov r9, 1

cycle:
    cmp r9, r8
    jg finish

    mov r11, r9
    imul r11, r9

    test r9, 1
    jz even_number

    add r10, r11
    jmp next_number

even_number:
    sub r10, r11

next_number:
    inc r9
    jmp cycle

finish:
    mov rax, 1
    mov rdi, 1
    mov rsi, result_msg
    mov rdx, result_len
    syscall

    mov rax, r10
    call print_int

    mov rax, 60
    xor rdi, rdi
    syscall

parse_int:
    xor rax, rax
    xor rdx, rdx

.parse_loop:
    mov dl, byte [rsi]
    cmp dl, '0'
    jb .parse_done
    cmp dl, '9'
    ja .parse_done

    sub dl, '0'
    imul rax, 10
    add rax, rdx
    inc rsi

    jmp .parse_loop

.parse_done:
    ret

print_int:
    mov rbx, 10
    mov rsi, output + 63
    mov byte [rsi], 10
    mov rcx, 1

    xor r8, r8
    test rax, rax
    jns .num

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
