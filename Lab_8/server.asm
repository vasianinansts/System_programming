; server.asm - Лабораторная работа 8, задание 1, вариант 6
; Сетевая игра "21 очко". Сервер - банкир: раздаёт карты игроку
; (клиенту), затем набирает карты себе и объявляет результат.
;
; Правила (колода 36 карт): 6-10 по номиналу, валет 2, дама 3,
; король 4, туз 11. Больше 21 - перебор. Два туза - "золотое очко" (21).
; Банкир берёт карты, пока у него меньше 17 очков.
;
; Протокол: сервер шлёт клиенту текст. Байт 1 в потоке означает
; "жду ответа", байт 2 - "игра окончена".

format ELF64

	public _start

	DECK_SIZE   = 36
	DEALER_STOP = 17         ; банкир берёт карты, пока очков меньше
	ASK         = 1          ; управляющий байт: клиент должен ответить
	FINISH      = 2          ; управляющий байт: конец игры
	MSG_NOSIGNAL = 0x4000    ; не завершать сервер, если клиент отключился

	section '.data' writeable

	urandom db "/dev/urandom", 0

	; struct sockaddr_in
	addr    dw 2             ; AF_INET
	        dw 0x3d9         ; порт 55555 (байты в сетевом порядке)
	        dd 0             ; любой адрес компьютера
	        dq 0
	addrlen = $ - addr

	reuse   dd 1             ; значение для setsockopt

	; Названия и очки карт: номер карты 0..8
	card_names  dq c6, c7, c8, c9, c10, cJ, cQ, cK, cA
	card_values db 6, 7, 8, 9, 10, 2, 3, 4, 11
	c6  db "6", 0
	c7  db "7", 0
	c8  db "8", 0
	c9  db "9", 0
	c10 db "10", 0
	cJ  db "валет", 0
	cQ  db "дама", 0
	cK  db "король", 0
	cA  db "туз", 0

	; Сообщения в консоль сервера
	s_wait db "Сервер игры 21 очко запущен на порту 55555. Ожидание игрока...", 0xa, 0
	s_conn db "Игрок подключился", 0xa, 0
	s_over db "Игра окончена", 0xa, 0
	s_err  db "Ошибка: не удалось открыть порт 55555", 0xa, 0

	; Сообщения игроку
	m_hello  db 0xa, "=== Игра 21 очко ===", 0xa
	         db "6-10 по номиналу, валет 2, дама 3, король 4, туз 11", 0xa, 0xa, 0
	m_card   db "Ваша карта: ", 0
	m_dcard  db "Карта банкира: ", 0
	m_sum    db "   (очков: ", 0
	m_close  db ")", 0xa, 0
	m_ask    db "Ещё карту? (y/n): ", 0
	m_dealer db 0xa, "Ход банкира.", 0xa, 0
	m_gold   db "Два туза - золотое очко!", 0xa, 0
	m_bust   db "Перебор! Вы проиграли.", 0xa, 0
	m_dbust  db "У банкира перебор. Вы выиграли!", 0xa, 0
	m_score1 db 0xa, "Ваши очки: ", 0
	m_score2 db ", очки банкира: ", 0
	m_win    db "Вы выиграли!", 0xa, 0
	m_lose   db "Вы проиграли.", 0xa, 0
	m_draw   db "Ничья.", 0xa, 0
	newline  db 0xa, 0
	ctrl_ask db ASK, 0
	ctrl_end db FINISH, 0

	section '.bss' writeable

	deck         rb DECK_SIZE  ; номера карт в колоде
	left         rq 1          ; сколько карт осталось
	rnd          rq 1          ; случайное число
	rfd          rq 1          ; дескриптор /dev/urandom
	sock         rq 1          ; сокет сервера
	client       rq 1          ; сокет игрока
	answer       rb 100        ; ответ игрока
	numbuf       rb 32
	player_sum   rq 1
	player_cards rq 1
	dealer_sum   rq 1
	dealer_cards rq 1

	section '.text' executable

_start:
	mov rax, 2               ; open("/dev/urandom")
	mov rdi, urandom
	xor rsi, rsi
	syscall
	mov [rfd], rax

	; socket(AF_INET, SOCK_STREAM, TCP)
	mov rdi, 2
	mov rsi, 1
	mov rdx, 6
	mov rax, 41
	syscall
	cmp rax, 0
	jl socket_error
	mov [sock], rax

	; setsockopt(SOL_SOCKET, SO_REUSEADDR): чтобы сервер можно было
	; сразу перезапустить, не дожидаясь освобождения порта системой
	mov rdi, [sock]
	mov rsi, 1
	mov rdx, 2
	mov r10, reuse
	mov r8, 4
	mov rax, 54
	syscall

	; bind - связываем сокет с портом
	mov rdi, [sock]
	mov rsi, addr
	mov rdx, addrlen
	mov rax, 49
	syscall
	cmp rax, 0
	jl socket_error

	; listen - начинаем принимать подключения
	mov rdi, [sock]
	mov rsi, 10
	mov rax, 50
	syscall
	cmp rax, 0
	jl socket_error

	mov rsi, s_wait
	call print_str

; Главный цикл: ждём игрока, играем, закрываем соединение, ждём следующего
accept_loop:
	mov rdi, [sock]
	xor rsi, rsi
	xor rdx, rdx
	mov rax, 43              ; accept
	syscall
	cmp rax, 0
	jl accept_loop
	mov [client], rax

	mov rsi, s_conn
	call print_str

	call play_game

	mov rdi, [client]        ; close(client)
	mov rax, 3
	syscall

	mov rsi, s_over
	call print_str
	mov rsi, s_wait
	call print_str
	jmp accept_loop

socket_error:
	mov rsi, s_err
	call print_str
	call exit

; play_game - одна партия с подключившимся игроком
play_game:
	call new_deck
	mov qword [player_sum], 0
	mov qword [player_cards], 0
	mov qword [dealer_sum], 0
	mov qword [dealer_cards], 0

	mov rsi, m_hello
	call send_str

	; Игрок получает две карты
	call player_take
	call player_take

	; Два туза с раздачи - золотое очко, считаем как 21
	cmp qword [player_sum], 22
	jne .player_loop
	mov rsi, m_gold
	call send_str
	mov qword [player_sum], 21

.player_loop:
	cmp qword [player_sum], 21
	jae .player_done         ; 21 или перебор - больше не спрашиваем

	mov rsi, m_ask
	call send_str
	mov rsi, ctrl_ask        ; просим клиента ответить
	call send_str

	xor rax, rax             ; read(client, answer, 100)
	mov rdi, [client]
	mov rsi, answer
	mov rdx, 100
	syscall
	cmp rax, 0
	jle .disconnected        ; игрок отключился

	cmp byte [answer], 'y'
	je .more
	cmp byte [answer], 'Y'
	je .more
	jmp .player_done
.more:
	call player_take
	jmp .player_loop

.player_done:
	cmp qword [player_sum], 21
	jbe .dealer
	mov rsi, m_bust
	call send_str
	jmp .finish

	; Ход банкира: две карты, затем берёт, пока очков меньше 17
.dealer:
	mov rsi, m_dealer
	call send_str
	call dealer_take
	call dealer_take
	cmp qword [dealer_sum], 22
	jne .dealer_loop
	mov rsi, m_gold
	call send_str
	mov qword [dealer_sum], 21
.dealer_loop:
	cmp qword [dealer_sum], DEALER_STOP
	jae .compare
	call dealer_take
	jmp .dealer_loop

.compare:
	mov rsi, m_score1
	call send_str
	mov rax, [player_sum]
	call send_num
	mov rsi, m_score2
	call send_str
	mov rax, [dealer_sum]
	call send_num
	mov rsi, newline
	call send_str

	cmp qword [dealer_sum], 21
	ja .dealer_bust
	mov rax, [player_sum]
	cmp rax, [dealer_sum]
	ja .win
	jb .lose
	mov rsi, m_draw
	jmp .result
.dealer_bust:
	mov rsi, m_dbust
	jmp .result
.win:
	mov rsi, m_win
	jmp .result
.lose:
	mov rsi, m_lose
.result:
	call send_str

.finish:
	mov rsi, ctrl_end        ; сообщаем клиенту, что игра окончена
	call send_str
.disconnected:
	ret

; new_deck - новая колода: 4 масти по 9 карт, номера 0..8
new_deck:
	xor rcx, rcx
	mov rbx, 9
.fill:
	mov rax, rcx
	xor rdx, rdx
	div rbx                  ; номер карты = i mod 9
	mov [deck + rcx], dl
	inc rcx
	cmp rcx, DECK_SIZE
	jb .fill
	mov qword [left], DECK_SIZE
	ret

; draw_card - вынимает из колоды случайную карту
; выход: rax - номер карты 0..8
draw_card:
	xor rax, rax             ; read(urandom, rnd, 8)
	mov rdi, [rfd]
	mov rsi, rnd
	mov rdx, 8
	syscall

	mov rax, [rnd]
	xor rdx, rdx
	div qword [left]         ; rdx - случайная позиция среди оставшихся карт

	xor rax, rax
	mov al, [deck + rdx]     ; берём карту
	; На её место ставим последнюю карту колоды, колода становится короче
	mov rcx, [left]
	dec rcx
	mov [left], rcx
	mov bl, [deck + rcx]
	mov [deck + rdx], bl
	ret

; player_take - игрок берёт карту, ему сообщается карта и сумма очков
player_take:
	call draw_card
	mov r13, rax
	mov rsi, m_card
	call send_str
	mov rsi, [card_names + r13*8]
	call send_str
	xor rax, rax
	mov al, [card_values + r13]
	add [player_sum], rax
	inc qword [player_cards]
	mov rsi, m_sum
	call send_str
	mov rax, [player_sum]
	call send_num
	mov rsi, m_close
	call send_str
	ret

; dealer_take - банкир берёт карту
dealer_take:
	call draw_card
	mov r13, rax
	mov rsi, m_dcard
	call send_str
	mov rsi, [card_names + r13*8]
	call send_str
	xor rax, rax
	mov al, [card_values + r13]
	add [dealer_sum], rax
	inc qword [dealer_cards]
	mov rsi, m_sum
	call send_str
	mov rax, [dealer_sum]
	call send_num
	mov rsi, m_close
	call send_str
	ret

; send_str - отправляет игроку строку, адрес строки в rsi.
; sendto с флагом MSG_NOSIGNAL: если игрок отключился, сервер
; не завершается аварийно, а просто получает ошибку
send_str:
	mov rax, rsi
	call len_str
	mov rdx, rax
	mov rdi, [client]
	mov r10, MSG_NOSIGNAL
	xor r8, r8
	xor r9, r9
	mov rax, 44              ; sendto
	syscall
	ret

; send_num - отправляет игроку число из rax
send_num:
	mov rsi, numbuf
	call number_str
	call send_str
	ret

	include 'func.asm'
