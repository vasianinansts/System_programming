format ELF64
public _start

SYS_WRITE = 1
SYS_CLONE = 56
SYS_EXIT = 60
SYS_WAIT4 = 61
CLONE_VM = 0x100
SIGCHLD = 17
EINTR = 4
STACK_SIZE = 16384

section '.rodata'

usage db 'Использование: ./2_4 N (N — целое число от 0 до 9223372036854775807)', 10
usage_len = $ - usage
process_error db 'Не удалось создать дочерний процесс или дождаться его завершения', 10
process_error_len = $ - process_error
result_label db 'Итоговая сумма: '
result_label_len = $ - result_label

section '.bss' writeable align 16

limit rq 1
plus_sum rq 1
minus_sum rq 1
plus_pid rq 1
minus_pid rq 1
status rd 1
number_buffer rb 21 ; До 19 цифр, знак и перевод строки
number_end:

align 16
plus_stack rb STACK_SIZE
plus_stack_top:
minus_stack rb STACK_SIZE
minus_stack_top:

section '.text' executable

_start:
	; argc должен быть равен 2: имя программы и один параметр N
	cmp qword [rsp], 2
	jne .usage

	; На стеке после argc и argv[0] лежит адрес строки argv[1]
	mov rsi, [rsp + 16]
	cmp byte [rsi], 0
	je .usage
	xor eax, eax
.parse:
	; Переводим символ в цифру и отклоняем всё вне диапазона 0–9
	movzx edx, byte [rsi]
	sub edx, '0'
	cmp edx, 9
	ja .usage
	imul rax, 10 ; Сдвигаем накопленное число на один разряд
	jo .usage ; Отклоняем число при переполнении
	add rax, rdx ; Добавляем очередную цифру
	jo .usage
	inc rsi
	cmp byte [rsi], 0
	jne .parse
	mov [limit], rax ; Оба ребёнка будут читать этот предел

	; CLONE_VM даёт доступ к общей памяти, SIGCHLD позволяет ждать через wait4
	; У каждого ребёнка свой стек и свой ячейка для результата
	mov esi, plus_stack_top ; Передаём вершину стека первого ребёнка
	call create_child
	jl .error
	mov [plus_pid], rax ; Родитель сохраняет PID для wait4

	mov esi, minus_stack_top
	call create_child
	jl .second_failed
	mov [minus_pid], rax

	; Сначала дожидаемся обоих процессов, затем читаем общие результаты
	mov rdi, [plus_pid]
	call wait_child
	mov r8d, eax ; Сохраняем результат первого ожидания
	mov rdi, [minus_pid]
	call wait_child
	or eax, r8d ; Ненулевое значение означает ошибку хотя бы у одного ребёнка
	jnz .error

	mov rsi, result_label
	mov edx, result_label_len
	call print_buffer
	mov rax, [plus_sum]
	sub rax, [minus_sum] ; Из суммы слагаемых со знаком плюс вычитаем вторую сумму
	call print_number
	xor edi, edi
	jmp .exit

.second_failed:
	; Второй ребёнок не создан, дожидаемся уже запущенного первого
	mov rdi, [plus_pid]
	call wait_child
.error:
	mov rsi, process_error
	mov edx, process_error_len
	jmp .report
.usage:
	mov rsi, usage
	mov edx, usage_len
.report:
	call print_buffer
	mov edi, 1
.exit:
	mov eax, SYS_EXIT
	syscall

; clone меняет rsp в дочернем процессе, поэтому там нельзя выполнить ret
; Родитель возвращается к месту вызова, ребёнок сразу переходит к расчёту
create_child:
	mov edi, CLONE_VM or SIGCHLD
	mov eax, SYS_CLONE
	syscall
	cmp rax, 0 ; Ноль получает ребёнок, PID получает родитель
	je .child
	ret
.child:
	; По адресу стека выбираем, какую сумму считать
	cmp rsi, plus_stack_top
	je plus_child
	jmp minus_child

plus_child:
	xor r8d, r8d ; Для прибавляемых элементов проверяем, что бит равен нулю
	mov edi, plus_sum
	jmp calculate_sum

minus_child:
	mov r8d, 2 ; Для вычитаемых элементов проверяем, что бит равен единице
	mov edi, minus_sum

calculate_sum:
	xor eax, eax
	mov ecx, 1 ; Нулевой элемент суммы можно пропустить
.next:
	cmp rcx, [limit]
	ja .done
	; Для 1, 2, 5, 6, ... у (i - 1) бит со значением 2 сброшен
	; Для 3, 4, 7, 8, ... этот бит установлен
	mov rdx, rcx
	dec rdx
	and edx, 2
	cmp edx, r8d
	jne .skip
	add rax, rcx ; Прибавляем число, если оно относится к группе этого ребёнка
.skip:
	inc rcx
	jmp .next
.done:
	mov [rdi], rax ; Записываем сумму в общую память перед выходом
	xor edi, edi
	mov eax, SYS_EXIT
	syscall

; Возвращаем 0 при успешном завершении ребёнка, 1 при ошибке
wait_child:
	mov esi, status ; Ядро запишет сюда статус завершения
	xor edx, edx
	xor r10d, r10d
.retry:
	mov eax, SYS_WAIT4
	syscall
	cmp rax, -EINTR
	je .retry ; Если ожидание прервано сигналом, повторяем вызов
	test rax, rax
	js .failed
	cmp dword [status], 0
	jne .failed
	xor eax, eax
	ret
.failed:
	mov eax, 1
	ret

; rax содержит итоговую сумму. Записываем цифры справа налево
print_number:
	mov r8, rax ; Сохраняем исходное число, чтобы проверить знак после деления
	test rax, rax
	jns .prepare
	neg rax
.prepare:
	mov rsi, number_end - 1
	mov byte [rsi], 10 ; Ставим перевод строки в конце буфера
	mov ecx, 10
.digits:
	xor edx, edx
	div rcx ; Остаток от деления на 10 даёт очередную цифру
	add dl, '0'
	dec rsi
	mov [rsi], dl
	test rax, rax
	jnz .digits
	test r8, r8
	jns .length
	dec rsi
	mov byte [rsi], '-'
.length:
	mov rdx, number_end
	sub rdx, rsi ; Длина записи от первого символа до конца буфера
	jmp print_buffer

; write(1, rsi, rdx) выводит буфер заданной длины
print_buffer:
	mov edi, 1
	mov eax, SYS_WRITE
	syscall
	ret
