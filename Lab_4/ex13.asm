
format ELF64
public _start

section ".data" writeable
    prompt db "Enter n: "
    prompt_len = $ - prompt
    newline db 10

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

    call parse_int
    mov r8, rax

    mov r9, 10

check_number:
    cmp r9, r8
    jg finish

    mov rax, r9
    xor rdx, rdx
    mov rbx, 10
    div rbx
    mov r10, rdx

    cmp r10, 0
    jz next_number

    xor rdx, rdx
    div rbx
    mov r11, rdx

    cmp r11, 0
    jz next_number

    mov rax, r9
    xor rdx, rdx
    div r10
    cmp rdx, 0
    jnz next_number

    mov rax, r9
    xor rdx, rdx
    div r11
    cmp rdx, 0
    jnz next_number

    mov rax, r9
    call print_int

next_number:
    inc r9
    jmp check_number

finish:
    mov rax, 60
    xor rdi, rdi
    syscall

parse_int:
    xor rax, rax
    xor rdx, rdx

.loop:
    mov dl, byte [rsi]
    cmp dl, '0'
    jb .done
    cmp dl, '9'
    ja .done

    sub dl, '0'
    imul rax, 10
    add rax, rdx
    inc rsi
    jmp .loop

.done:
    ret

print_int:
    mov rbx, 10            
    mov rsi, output + 63   
    mov byte [rsi], 10      
    mov rcx, 1              

.num:
    xor rdx, rdx
    div rbx               
    add dl, '0'
    dec rsi
    mov [rsi], dl
    inc rcx
    cmp rax, 0
    jnz .num

    mov dl, [rsi]
    mov rdi, rsi

.loopdop:
    inc rdi
    cmp byte [rdi], 10 
    je .ret 
    cmp [rdi], dl
    jne .print
    jmp .loopdop

.print:
    mov rax, 1           
    mov rdi, 1             
    mov rdx, rcx             
    syscall
.ret:
    ret
