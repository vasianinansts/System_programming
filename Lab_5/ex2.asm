format ELF64
public _start

section ".data" writeable
    err_args db "Usage: ./ex2 input.txt output.txt n", 10
    err_len = $ - err_args
    err_file db "Error opening file", 10
    err_file_len = $ - err_file
    newline db 10

section ".bss" writeable
    input_char rb 1

section ".text" executable

_start:
    pop r8               ; R8 = argc
    cmp r8, 4
    jne error_args

    pop rdi                     ; argv[0] = "./ex2" — пропускаем
    pop rdi                     ; argv[1] = имя входного файла
    mov rax, 2
    xor rsi, rsi
    syscall

    test rax, rax
    js error_file
    mov r12, rax

    ; Создаём выходной файл
    pop rdi                     ; argv[2] = имя выходного файла
    mov rax, 2
    mov rsi, 577                ; флаги O_WRONLY | O_CREAT | O_TRUNC
    mov rdx, 420                ; права доступа 0644 в восьмеричной системе счисления
    syscall
    test rax, rax
    js error_file
    mov r13, rax

    ; Преобразуем n в число
    pop rsi                     ; argv[3] = строка с n
    call parse_int
    mov r10, rax

    test r10, r10
    jz error_args

    xor r9, r9                 ; Счётчик символов

read_loop:
    ; Читаем один символ
    mov rax, 0
    mov rdi, r12
    mov rsi, input_char
    mov rdx, 1
    syscall

    test rax, rax
    jle finish

    inc r9
    cmp r9, r10                 ; Сравниваем количество прочитанных символов с числом n
    jne read_loop

    ; Записываем каждый n-й символ
    mov rax, 1
    mov rdi, r13
    mov rsi, input_char
    mov rdx, 1
    syscall

    xor r9, r9                  ; Обнуляем счётчик, чтобы начать отсчёт следующих n символов
    jmp read_loop

finish:
    mov rax, 1
    mov rdi, r13
    mov rsi, newline
    mov rdx, 1
    syscall
    
    ; Закрываем файлы
    mov rax, 3
    mov rdi, r12
    syscall

    mov rax, 3
    mov rdi, r13
    syscall

    mov rax, 60
    xor rdi, rdi
    syscall

error_file:
    mov rax, 1
    mov rdi, 2
    mov rsi, err_file
    mov rdx, err_file_len
    syscall
    jmp exit

error_args:
    mov rax, 1
    mov rdi, 2
    mov rsi, err_args
    mov rdx, err_len
    syscall

exit:
    mov rax, 60
    mov rdi, 1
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
