format ELF64
public _start

section ".data" writeable
    err_args db "Error: invalid arguments (need dir and n)", 10
    err_len = $ - err_args

section ".bss" writeable
    dir_path rb 256
    filename_buf rb 16

section ".text" executable

_start:
    mov r8, [rsp]
    cmp r8, 3
    jl .error

    ; Извлекаем и копируем путь к каталогу из argv[1]
    mov rsi, [rsp + 16]
    lea rdi, [dir_path]

.copy_dir:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    test al, al
    jnz .copy_dir

    ; Извлекаем и переводим аргумент n из строки в число
    mov rsi, [rsp + 24]
    xor rax, rax
    xor rcx, rcx

.conv_n:
    movzx rdx, byte [rsi + rcx]
    test rdx, rdx
    jz .conv_done
    sub rdx, '0'
    cmp rdx, 9
    ja .error
    imul rax, rax, 10
    add rax, rdx
    inc rcx
    jmp .conv_n

.conv_done:
    test rax, rax
    jle .error
    mov r12, rax                        ; r12 — счетчик оставшихся файлов для создания

    ; Переход в целевой каталог через chdir (системный вызов 80)
    mov rax, 80
    lea rdi, [dir_path]
    syscall
    test rax, rax
    js .error

.create_loop:
    test r12, r12
    jle .success                        ; Выход, когда все n файлов созданы

    lea rdi, [filename_buf]
    mov r13, 6                          ; Длина случайного имени файла (6 символов)

.gen_chars:
    ; Генерация случайного числа через аппаратную инструкцию rdrand
.retry_rand:
    rdrand rax
    jnc .retry_rand

    xor rdx, rdx
    mov r14, 26
    div r14
    add dl, 'a'                         ; Преобразование в букву латинского алфавита (a-z)
    mov [rdi], dl
    inc rdi
    dec r13
    jnz .gen_chars

    mov byte [rdi], 0

    ; Создание файла через open  с флагами O_CREAT | O_EXCL
    mov rax, 2
    lea rdi, [filename_buf]
    mov rsi, 193                        ; O_WRONLY | O_CREAT | O_EXCL
    mov rdx, 0x1A4                      ; Права доступа 0644
    syscall

    test rax, rax
    jns .file_created
    cmp rax, -17                        ; Проверка ошибки EEXIST, если такое имя уже есть
    je .create_loop                     ; Если файл существует, пересоздаем имя
    jmp .error

.file_created:
    mov rdi, rax
    mov rax, 3                          ; закрытие дескриптора созданного файла через close
    syscall

    dec r12                             ; Уменьшаем счетчик оставшихся файлов
    jmp .create_loop

.success:
    mov rax, 60
    xor rdi, rdi
    syscall

.error:
    mov rax, 1
    mov rdi, 2
    mov rsi, err_args
    mov rdx, err_len
    syscall

    mov rax, 60
    mov rdi, 1
    syscall
