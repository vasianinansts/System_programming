; Вариант 6: массив в куче (brk).
; Аргументы из C приходят в rdi, rsi, rdx, результат - в rax.

format ELF64

public create_array
public fill_random
public count_primes
public array_sum
public reverse_array
public free_array

section '.data' writeable
array_begin dq 0          ; начало массива в куче
urandom     db "/dev/urandom", 0

section '.text' executable

; unsigned long *create_array(unsigned long n)
; Возвращает адрес массива или 0, если память не выделена.
create_array:
    push rbx
    mov rbx, rdi

    mov rax, 12
    xor rdi, rdi              ; brk(0) - текущая граница кучи
    syscall
    mov [array_begin], rax

    mov rdi, rbx              ; новая граница = начало + n*8
    shl rdi, 3
    add rdi, rax
    mov rdx, rdi
    mov rax, 12
    syscall

    cmp rax, rdx              ; граница не сдвинулась - памяти нет
    jb .fail

    mov rax, [array_begin]
    pop rbx
    ret
.fail:
    mov qword [array_begin], 0
    xor rax, rax
    pop rbx
    ret

; void fill_random(unsigned long *a, unsigned long n, unsigned long max)
; Числа от 0 до max-1: читаем случайные байты из /dev/urandom
; прямо в массив, затем берём остаток от деления каждого числа на max.
fill_random:
    test rsi, rsi
    jz .done
    test rdx, rdx
    jz .done

    push rbx                  ; rbx, r12, r13 по соглашению нужно сохранить
    push r12
    push r13
    mov rbx, rdi              ; адрес массива
    mov r12, rsi              ; n
    mov r13, rdx              ; max

    mov rax, 2                ; open("/dev/urandom", O_RDONLY)
    mov rdi, urandom
    xor rsi, rsi
    syscall
    mov r8, rax

    xor rax, rax              ; read(fd, массив, n*8)
    mov rdi, r8
    mov rsi, rbx
    mov rdx, r12
    shl rdx, 3
    syscall

    mov rax, 3                ; close(fd)
    mov rdi, r8
    syscall

    xor rcx, rcx
.loop:
    mov rax, [rbx + rcx*8]
    xor rdx, rdx
    div r13                   ; rdx = число mod max
    mov [rbx + rcx*8], rdx
    inc rcx
    cmp rcx, r12
    jb .loop

    pop r13
    pop r12
    pop rbx
.done:
    ret

; unsigned long count_primes(unsigned long *a, unsigned long n)
; Перебор делителей d от 2, пока d*d <= x.
count_primes:
    xor r8, r8                ; счётчик простых
    test rsi, rsi
    jz .done
    mov r9, rdi
    mov r10, rsi
.next:
    mov r11, [r9]             ; проверяемое число x
    cmp r11, 2
    jb .skip                  ; 0 и 1 не простые
    mov rcx, 2                ; делитель d
.try:
    mov rax, rcx
    mul rcx                   ; rdx:rax = d*d
    test rdx, rdx
    jnz .prime                ; d*d больше 64 бит - точно больше x
    cmp rax, r11
    ja .prime                 ; d*d > x - делителей нет
    mov rax, r11
    xor rdx, rdx
    div rcx
    test rdx, rdx
    jz .skip                  ; разделилось - составное
    inc rcx
    jmp .try
.prime:
    inc r8
.skip:
    add r9, 8
    dec r10
    jnz .next
.done:
    mov rax, r8
    ret

; unsigned long array_sum(unsigned long *a, unsigned long n)
array_sum:
    xor rax, rax
    test rsi, rsi
    jz .done
.loop:
    add rax, [rdi]
    add rdi, 8
    dec rsi
    jnz .loop
.done:
    ret

; void reverse_array(unsigned long *a, unsigned long n)
; Два указателя идут с концов навстречу друг другу и меняют элементы.
reverse_array:
    cmp rsi, 2
    jb .done
    dec rsi                   ; адрес последнего элемента = a + (n-1)*8
    shl rsi, 3
    add rsi, rdi
.loop:
    mov rax, [rdi]
    mov rdx, [rsi]
    mov [rdi], rdx
    mov [rsi], rax
    add rdi, 8
    sub rsi, 8
    cmp rdi, rsi
    jb .loop                  ; пока не встретились
.done:
    ret

; void free_array(void)
; Возвращает границу кучи на начало массива.
free_array:
    mov rdi, [array_begin]
    test rdi, rdi
    jz .done
    mov rax, 12
    syscall
    mov qword [array_begin], 0
.done:
    ret
