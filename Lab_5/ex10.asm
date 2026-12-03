format ELF64
public _start

section ".data" writeable
    err_args db "Usage: ./ex10 input.txt output.txt", 10
    err_len = $ - err_args
    err_file db "Error opening file", 10
    err_file_len = $ - err_file

section ".bss" writeable
    input_char rb 2
    sentence_buf rb 4096 

section ".text" executable

_start:
    pop r8                    ; R8 = argc
    cmp r8, 3
    jne error_args

    ; Открываем входной файл
    pop rdi                   ; argv[0] = "./ex10" — пропускаем
    pop rdi                   ; argv[1] = имя входного файла
    mov rax, 2
    xor rsi, rsi              ; флаги O_RDONLY
    syscall

    test rax, rax
    js error_file
    mov r12, rax

    ; Создаём выходной файл
    pop rdi                   ; argv[2] = имя выходного файла
    mov rax, 2 
    mov rsi, 577              ; флаги O_WRONLY | O_CREAT | O_TRUNC
    mov rdx, 420              ; права доступа 0644 в восьмеричной системе счисления
    syscall
    test rax, rax
    js error_file
    mov r13, rax

    xor r14, r14              ; Длина текущего предложения
    xor r9, r9                ; Флаг конца предложения

read_loop:
    ; Читаем один символ
    mov rax, 0 
    mov rdi, r12   
    mov rsi, input_char 
    mov rdx, 2
    syscall

    test rax, rax 
    jle end_input


    test r9, r9               ; предложение только что закончилось?
    jz save_char              ; нет — просто сохраняем символ

    cmp byte [input_char], ' ' 
    je write_separator
    cmp byte [input_char], 9  
    je write_separator
    cmp byte [input_char], 10 
    je write_separator
    cmp byte [input_char], 13 
    je write_separator

    xor r9, r9                ; началось новое предложение — сбрасываем флаг

save_char:
    ; Добавляем символ в буфер
    mov rdi, sentence_buf     ; RDI = начало буфера предложения
    mov al, [input_char]      ; AL = прочитанный символ
    mov [rdi + r14], al       ; кладём его на позицию R14
    inc r14 

    ; Проверяем конец предложения
    cmp byte [input_char], '.'
    je reverse_sentence
    cmp byte [input_char], '!'
    je reverse_sentence
    cmp byte [input_char], '?'
    je reverse_sentence

    jmp read_loop             ; предложение не закончилось — читаем дальше

write_separator:
    ; Записываем пробел или перенос строки без изменения
    mov rax, 1   
    mov rdi, r13    
    mov rsi, input_char  
    mov rdx, 2
    syscall
    jmp read_loop

reverse_sentence:
    ; Выводим предложение в обратном порядке
    mov r15, r14            

reverse_loop:
    test r15, r15             ; дошли до начала?
    jz sentence_done

    dec r15
    dec r15                           ; к предыдущему символу
    mov al, [sentence_buf + r15]    
    mov [input_char], al              

    mov rax, 1             
    mov rdi, r13             
    mov rsi, input_char       
    mov rdx, 2
    syscall

    jmp reverse_loop

sentence_done:
    xor r14, r14              ; буфер предложения снова пуст
    mov r9, 1                 ; флаг: предложение закончилось
    jmp read_loop

end_input:
    ; Переворачиваем остаток, если файл не заканчивается знаком
    test r14, r14             ; в буфере что-то осталось?
    jz close_files            ; нет — сразу закрываем файлы

    mov r15, r14              ; R15 = индекс, идём с конца остатка

reverse_last:
    test r15, r15             ; дошли до начала?
    jz close_files

    dec r15
    dec r15                          ; к предыдущему символу
    mov al, [sentence_buf + r15]   
    mov [input_char], al           

    mov rax, 1            
    mov rdi, r13             
    mov rsi, input_char     
    mov rdx, 2
    syscall

    jmp reverse_last

close_files:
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

    mov rax, 60          
    mov rdi, 1            
    syscall

error_args:
    mov rax, 1         
    mov rdi, 2         
    mov rsi, err_args   
    mov rdx, err_len
    syscall

    mov rax, 60  
    mov rdi, 1  
    syscall
