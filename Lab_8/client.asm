; client.asm - Лабораторная работа 8, задание 1, вариант 6
; Клиент игры "21 очко". Подключается к серверу, печатает всё,
; что тот присылает. Получив байт 1, читает ответ с клавиатуры
; и отправляет серверу. Получив байт 2, завершает работу.

format ELF64

	public _start

	ASK    = 1
	FINISH = 2

	section '.data' writeable

	; struct sockaddr_in сервера
	addr    dw 2             ; AF_INET
	        dw 0x3d9         ; порт 55555
	        db 127, 0, 0, 1  ; адрес сервера 127.0.0.1 (этот же компьютер)
	        dq 0
	addrlen = $ - addr

	e_conn db "Не удалось подключиться к серверу", 0xa, 0

	section '.bss' writeable

	sock  rq 1
	sym   rb 1               ; очередной принятый байт
	input rb 100             ; ответ игрока

	section '.text' executable

_start:
	; socket(AF_INET, SOCK_STREAM, TCP)
	mov rdi, 2
	mov rsi, 1
	mov rdx, 6
	mov rax, 41
	syscall
	mov [sock], rax

	; connect - подключаемся к серверу
	mov rdi, [sock]
	mov rsi, addr
	mov rdx, addrlen
	mov rax, 42
	syscall
	cmp rax, 0
	jl connect_error

; Читаем данные от сервера по одному байту
receive:
	xor rax, rax             ; read(sock, sym, 1)
	mov rdi, [sock]
	mov rsi, sym
	mov rdx, 1
	syscall
	cmp rax, 0
	jle quit                 ; сервер закрыл соединение

	cmp byte [sym], ASK      ; И в лобби, и во время хода сервер запрашивает ответ одним байтом
	je answer
	cmp byte [sym], FINISH   ; Сервер присылает этот байт после результата партии
	je quit

	mov rax, 1               ; обычный символ - печатаем
	mov rdi, 1
	mov rsi, sym
	mov rdx, 1
	syscall
	jmp receive

; Сервер ждёт ответа: читаем строку с клавиатуры и отправляем её
answer:
	xor rax, rax             ; read(0, input, 100)
	xor rdi, rdi
	mov rsi, input
	mov rdx, 100
	syscall
	cmp rax, 0
	jle quit
	mov rdx, 1               ; Отправляем только первый символ, например y или n
	mov rax, 1               ; write(sock, input, rdx)
	mov rdi, [sock]
	mov rsi, input
	syscall
	jmp receive

connect_error:
	mov rsi, e_conn
	call print_str

quit:
	mov rdi, [sock]          ; close(sock)
	mov rax, 3
	syscall
	call exit

	include 'func.asm'
