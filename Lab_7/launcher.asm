format ELF64

public _start

section '.data' writeable

	msg_prompt db "Введите путь и аргументы программы (exit - выход): ", 0
	msg_err db "Не удалось запустить программу", 0xa, 0
	msg_done1 db "Процесс ", 0
	msg_done2 db " завершился с кодом ", 0
	cmd_exit db "exit", 0

section '.bss' writeable

	buffer rb 200 ; введённая команда
	argv rq 101 ; До 100 слов в 199 байтах и завершающий NULL.
	numbuf rb 32
	envp rq 1 ; адрес переменных окружения
	status rq 1 ; код завершения дочернего процесса
	pid rq 1

section '.text' executable

include 'func.asm'

_start:
	mov rax, [rsp] ; Читаем argc со стека.
	add rax, 2 ; Учитываем ячейки argc и нуля после argv.
	shl rax, 3 ; Умножаем на 8 и получаем смещение в байтах.
	add rax, rsp ; Получаем адрес начала массива окружения.
	mov [envp], rax ; Сохраняем адрес для execve.

main_loop:
	mov rsi, msg_prompt
	call print_str

	; read(0, buffer, 199)
	xor rax, rax
	xor rdi, rdi
	mov rsi, buffer
	mov rdx, 199
	syscall
	cmp rax, 0
	jle quit ; Конец ввода или ошибка чтения.

	; Делаем из ввода строку: обрезаем её на первом переводе строки
	mov byte [buffer + rax], 0
	xor rcx, rcx
.find_end:
	mov al, [buffer + rcx]
	cmp al, 0
	je .check
	cmp al, 10
	je .cut
	inc rcx
	jmp .find_end
.cut:
	mov byte [buffer + rcx], 0
.check:
	call split_command
	mov rsi, [argv]
	test rsi, rsi
	jz main_loop ; В команде нет слов.

	mov rdi, cmd_exit
	call str_equal
	cmp rax, 1
	je quit

	; fork: в родителе rax = PID ребёнка, в ребёнке rax = 0
	mov rax, 57
	syscall
	cmp rax, 0
	je child

	; Родитель: wait4(pid, &status, 0, 0) - ждём завершения ребёнка
	mov [pid], rax
	mov rdi, rax
	mov rsi, status ; адрес, куда язапишется статус.
	xor rdx, rdx ; Параметры ожидания = 0.
	xor r10, r10
	mov rax, 61 ;wait4
	syscall

	; "Процесс <pid> завершился с кодом <код>"
	mov rsi, msg_done1
	call print_str
	mov rax, [pid]
	mov rsi, numbuf
	call number_str
	call print_str
	mov rsi, msg_done2
	call print_str
	mov rax, [status]
	shr rax, 8               ; код возврата лежит во втором байте status
	and rax, 0xff
	mov rsi, numbuf
	call number_str
	call print_str
	call new_line
	jmp main_loop

; Дочерний процесс: заменяет себя запускаемой программой
child:
	mov rdi, [argv] ; Первый аргумент execve — путь из argv[0].
	mov rsi, argv	; Второй аргумент — адрес массива argv.
	mov rdx, [envp]	; Третий аргумент — сохранённый адрес массива окружения.
	mov rax, 59              ; execve
	syscall

	; если execve не смог запустить программу
	mov rsi, msg_err
	call print_str
	mov rdi, 1               ; код возврата 1 - ошибка
	mov rax, 60
	syscall

quit:
	call new_line
	call exit

; Сохраняет адреса слов в argv
split_command:
	mov rsi, buffer
	mov rdi, argv
.word:
	cmp byte [rsi], 0 ; Проверяем, есть ли ещё слово.
	je .done

	mov [rdi], rsi ; Сохраняем адрес начала слова.
	add rdi, 8

.scan_word:
	; Ищем разделитель или нулевой байт в конце команды.
	inc rsi
	mov al, [rsi]
	cmp al, 0
	je .done
	cmp al, ' '
	jne .scan_word

	mov byte [rsi], 0 ; Заменяем пробел нулём, чтобы завершить слово.
	inc rsi
	jmp .word
.done:
	mov qword [rdi], 0 ; Ставим NULL после последнего адреса в argv.
	ret

; str_equal - сравнивает строки по адресам rsi и rdi
; выход: rax = 1, если строки равны, иначе 0
str_equal:
	xor rcx, rcx
.loop:
	mov al, [rsi + rcx]
	cmp al, [rdi + rcx]
	jne .no
	cmp al, 0
	je .yes                  ; дошли до конца обеих строк
	inc rcx
	jmp .loop
.yes:
	mov rax, 1
	ret
.no:
	xor rax, rax
	ret
