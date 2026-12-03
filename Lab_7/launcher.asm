;; launcher.asm - Лабораторная работа 7, задание 1
;; Родительский процесс ждёт ввода имени программы (например, lab6),
;; запускает её в дочернем процессе (fork + execve), дожидается её
;; завершения (wait4) и снова ждёт команду. "exit" или Ctrl+D - выход.

format ELF64

	public _start

	section '.data' writeable

	msg_prompt db "Введите имя программы (exit - выход): ", 0
	msg_err    db "Не удалось запустить программу", 0xa, 0
	msg_done1  db "Процесс ", 0
	msg_done2  db " завершился с кодом ", 0
	cmd_exit   db "exit", 0
	argv       dq 0, 0       ; argv[0] = путь к программе, argv[1] = NULL

	section '.bss' writeable

	buffer rb 200            ; введённое имя
	path   rb 210            ; путь для execve
	numbuf rb 32
	envp   rq 1              ; адрес переменных окружения
	status rq 1              ; код завершения дочернего процесса
	pid    rq 1

	section '.text' executable

_start:
	;; На стеке при запуске: argc, argv[0..argc-1], 0, envp[0], ...
	;; Значит, envp = rsp + 8*(argc + 2).
	;; Окружение передаём запускаемой программе: без переменной TERM
	;; программа на ncurses (лаба 6) не сможет работать с терминалом.
	mov rax, [rsp]
	add rax, 2
	shl rax, 3
	add rax, rsp
	mov [envp], rax

main_loop:
	mov rsi, msg_prompt
	call print_str

	;; read(0, buffer, 199)
	xor rax, rax
	xor rdi, rdi
	mov rsi, buffer
	mov rdx, 199
	syscall
	cmp rax, 0
	jle quit                 ; конец ввода (Ctrl+D)

	;; Делаем из ввода строку: обрезаем её на первом переводе строки
	mov byte [buffer + rax], 0
	xor rcx, rcx
.find_end:
	mov al, [buffer + rcx]
	cmp al, 0
	je .check
	cmp al, 0xa
	je .cut
	inc rcx
	jmp .find_end
.cut:
	mov byte [buffer + rcx], 0
.check:
	cmp byte [buffer], 0
	je main_loop             ; пустая строка - спрашиваем снова

	mov rsi, buffer
	mov rdi, cmd_exit
	call str_equal
	cmp rax, 1
	je quit

	call make_path

	;; fork: в родителе rax = PID ребёнка, в ребёнке rax = 0
	mov rax, 57
	syscall
	cmp rax, 0
	je child

	;; Родитель: wait4(pid, &status, 0, 0) - ждём завершения ребёнка
	mov [pid], rax
	mov rdi, rax
	mov rsi, status
	xor rdx, rdx
	xor r10, r10
	mov rax, 61
	syscall

	;; "Процесс <pid> завершился с кодом <код>"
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

;; Дочерний процесс: заменяет себя запускаемой программой
child:
	mov rax, path
	mov [argv], rax
	mov rdi, path
	mov rsi, argv
	mov rdx, [envp]
	mov rax, 59              ; execve
	syscall

	;; Сюда попадаем, только если execve не смог запустить программу
	mov rsi, msg_err
	call print_str
	mov rdi, 1               ; код возврата 1 - ошибка
	mov rax, 60
	syscall

quit:
	call new_line
	call exit

;; str_equal - сравнивает строки по адресам rsi и rdi
;; выход: rax = 1, если строки равны, иначе 0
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

;; make_path - строит путь для execve в path.
;; execve не ищет программу по каталогам, поэтому имя без '/'
;; (например, lab6) превращаем в ./lab6 - файл в текущем каталоге.
make_path:
	xor rcx, rcx
.find:
	mov al, [buffer + rcx]
	cmp al, 0
	je .no_slash
	cmp al, '/'
	je .as_is                ; уже указан путь - берём как есть
	inc rcx
	jmp .find
.no_slash:
	mov byte [path], '.'
	mov byte [path + 1], '/'
	mov rdi, path + 2
	jmp .copy
.as_is:
	mov rdi, path
.copy:
	xor rcx, rcx
.copy_loop:
	mov al, [buffer + rcx]
	mov [rdi + rcx], al
	inc rcx
	cmp al, 0
	jne .copy_loop
	ret

	include 'func.asm'
