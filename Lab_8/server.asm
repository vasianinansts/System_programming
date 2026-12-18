format ELF64
public _start

DECK_SIZE = 36
DEALER_STOP = 17
ASK = 1
FINISH = 2
MAX_PLAYERS = 6
MSG_NOSIGNAL = 0x4000

section '.data' writeable

    urandom db '/dev/urandom', 0

    struc sockaddr_in
    {
        .sin_family dw 2                ; AF_INET
        .sin_port dw 0x3d9              ; порт 55555
        .sin_addr dd 0                  ; все локальные IPv4-адреса
        .sin_zero_1 dd 0
        .sin_zero_2 dd 0
    }

    addr sockaddr_in
    addrlen = $ - addr
    reuse dd 1

    card_names dq c6, c7, c8, c9, c10, cJ, cQ, cK, cA
    card_values db 6, 7, 8, 9, 10, 2, 3, 4, 11
    c6 db '6', 0
    c7 db '7', 0
    c8 db '8', 0
    c9 db '9', 0
    c10 db '10', 0
    cJ db 'валет', 0
    cQ db 'дама', 0
    cK db 'король', 0
    cA db 'туз', 0

    s_wait db 'Сервер игры 21 очко запущен на порту 55555. Ожидание игрока...', 10, 0
    s_conn db 'Игрок подключился', 10, 0
    s_over db 'Игра окончена', 10, 0
    s_err db 'Ошибка: не удалось открыть порт 55555', 10, 0

    m_hello db 10, '=== Игра 21 очко ===', 10
            db '6-10 по номиналу, валет 2, дама 3, король 4, туз 11', 10, 10, 0
    m_start db 'Начать игру? (y/n): ', 0
    m_wait db 'Ждём других игроков.', 10, 0
    m_full db 'Все места заняты. Подключитесь к следующей партии.', 10, 0
    m_turn db 10, 'Ваш ход.', 10, 0
    m_empty db 'Дополнительных карт для этого хода больше нет.', 10, 0
    m_card db 'Ваша карта: ', 0
    m_dcard db 'Карта банкира: ', 0
    m_sum db '   (очков: ', 0
    m_close db ')', 10, 0
    m_ask db 'Ещё карту? (y/n): ', 0
    m_dealer db 10, 'Ход банкира.', 10, 0
    m_gold db 'Два туза - золотое очко!', 10, 0
    m_bust db 'Перебор! Вы проиграли.', 10, 0
    m_dbust db 'У банкира перебор. Вы выиграли!', 10, 0
    m_score1 db 10, 'Ваши очки: ', 0
    m_score2 db ', очки банкира: ', 0
    m_win db 'Вы выиграли!', 10, 0
    m_lose db 'Вы проиграли.', 10, 0
    m_draw db 'Ничья.', 10, 0
    newline db 10, 0
    ctrl_ask db ASK, 0
    ctrl_end db FINISH, 0

section '.bss' writeable

    deck rb DECK_SIZE                   ; номера карт в колоде
    left rq 1                           ; сколько карт осталось
    rnd rq 1
    rfd rq 1                            ; дескриптор /dev/urandom
    sock rq 1                           ; сокет сервера
    client rq 1                         ; сокет игрока
    player_count rq 1                   ; сколько игроков сейчас в лобби или партии
    sockets rq MAX_PLAYERS              ; сокет каждого игрока в порядке подключения
    scores rq MAX_PLAYERS               ; очки игрока с тем же индексом в sockets
    answer rb 1
    numbuf rb 32
    player_sum rq 1
    dealer_sum rq 1

section '.text' executable

include 'func.asm'
_start:
    mov rax, 2                          ; open("/dev/urandom", O_RDONLY)
    mov rdi, urandom
    xor rsi, rsi
    syscall
    mov [rfd], rax

    mov rax, 41                         ; socket(AF_INET, SOCK_STREAM, TCP)
	mov rdi, 2   						; AF_INET
	mov rsi, 1   						; SOCK_STREAM
	mov rdx, 6   						; IPPROTO_TCP
    syscall
    cmp rax, 0
    jl socket_error
    mov [sock], rax						; дескриптор сокета

    mov eax, 54                         ; setsockopt(SOL_SOCKET, SO_REUSEADDR)
    mov rdi, [sock]
    mov esi, 1
    mov edx, 2
    mov r10, reuse
    mov r8d, 4
    syscall

    mov rax, 49                         ; bind(sock, &addr, addrlen) связываем сокет с портом
    mov rdi, [sock]
    mov rsi, addr
    mov rdx, addrlen
    syscall
    cmp rax, 0
    jl socket_error

    mov rax, 50                         ;listen(sock, 10) переводим сокет в режим прослушивания
    mov rdi, [sock]
    mov rsi, 10
    syscall
    cmp rax, 0
    jl socket_error

    mov rsi, s_wait
    call print_str

; Лобби обрабатывает один ответ на вопрос о старте и затем принимает следующее подключение
accept_loop:
    mov rax, 43                         ; accept(sock, NULL, NULL) ждём подключения игрока
    mov rdi, [sock]
    xor rsi, rsi
    xor rdx, rdx
    syscall
    cmp rax, 0
    jl accept_loop
    mov [client], rax 					; номер сокета игрока

    mov rsi, s_conn
    call print_str

    ; Сохраняем подключение. Ответ «нет» оставляет игрока в лобби
    mov rsi, m_start
    call ask_player
    cmp eax, -1
    je .close_new
    cmp eax, 1
    je .start

    ; Оставляем последнее место свободным, пока кто-нибудь не начнёт игру
    cmp qword [player_count], MAX_PLAYERS - 1
    jae .full
    call add_player
    mov rsi, m_wait
    call send_str
    jmp accept_loop

; закрываем соединение с новым игроком, который хочет ждать, когда в лобби уже ждут максимум игроков
.full:
    mov rsi, m_full
    call send_str
    mov rsi, ctrl_end
    call send_str
.close_new:
    mov eax, 3							;close(client)
    mov rdi, [client]
    syscall
    jmp accept_loop

.start:
    call add_player                    ; Согласившийся игрок тоже участвует в партии
    call play_game
    mov qword [player_count], 0         ; Партия закончилась, открываем новое лобби
    mov rsi, s_over
    call print_str
    mov rsi, s_wait
    call print_str
    jmp accept_loop

socket_error:
    mov rsi, s_err
    call print_str

    mov eax, 60
    mov edi, 1
    syscall

add_player:
    mov rax, [player_count]
    mov rdx, [client]
    mov [sockets + rax*8], rdx
    inc qword [player_count]
    ret

; Сначала сообщаем о старте всем, затем даём игрокам ходить по очереди
play_game:
    call new_deck
    mov qword [dealer_sum], 0
    mov rsi, m_hello
    call broadcast

    xor r12, r12                       ; Индекс игрока в порядке подключения
.turn:
    mov rax, [sockets + r12*8]
    mov [client], rax
    call play_turn
    mov [scores + r12*8], rax           ; Запоминаем очки или -1, если игрок отключился
    inc r12
    cmp r12, [player_count]
    jb .turn

    ; У всех игроков одна колода и один ход банкира
    mov rsi, m_dealer
    call broadcast
    cmp qword [left], 2
    jb .dealer_loop
    call dealer_take
    call dealer_take
    cmp qword [dealer_sum], 22
    jne .dealer_loop
    mov rsi, m_gold
    call broadcast
    mov qword [dealer_sum], 21
.dealer_loop:
    cmp qword [left], 0
    je .results
    cmp qword [dealer_sum], DEALER_STOP
    jae .results
    call dealer_take
    jmp .dealer_loop

.results:
    ; Для каждого участника сравниваем его очки с одним и тем же счётом банкира
    xor r12, r12
.result:
    mov rax, [sockets + r12*8]
    mov [client], rax
    cmp qword [scores + r12*8], -1
    je .close
    mov rax, [scores + r12*8]
    mov [player_sum], rax
    call send_result
    mov rsi, ctrl_end                  ; Клиент завершится после получения байта FINISH
    call send_str
.close:
    mov eax, 3
    mov rdi, [client]
    syscall
    inc r12
    cmp r12, [player_count]
    jb .result
    ret

; Раздаёт игроку две карты и обрабатывает его ответы до конца хода
play_turn:
    mov qword [player_sum], 0
    mov rsi, m_turn
    call send_str
    cmp qword [left], 2
    jb .empty
    call player_take
    call player_take
    cmp qword [player_sum], 22
    jne .next
    mov rsi, m_gold
    call send_str
    mov qword [player_sum], 21

.next:
    cmp qword [player_sum], 21
    jae .done
    ; Оставляем по две начальные карты следующим игрокам и банкиру
    mov rax, [player_count]
    sub rax, r12
    shl rax, 1
    cmp [left], rax
    jbe .empty

    mov rsi, m_ask
    call ask_player
    cmp eax, -1
    je .disconnected
    test eax, eax
    jz .done
    call player_take
    jmp .next
.empty:
    mov rsi, m_empty
    call send_str
.done:
    mov rax, [player_sum]
    ret
.disconnected:
    mov rax, -1
    ret

; Отправляем вопрос и байт ASK, чтобы клиент начал читать клавиатуру
; Результат в eax равен 1 для y, 0 для n или -1 при обрыве связи
ask_player:
    push rsi
.repeat:
    mov rsi, [rsp]
    call send_str
    test rax, rax
    js .disconnected
    mov rsi, ctrl_ask
    call send_str
    test rax, rax
    js .disconnected
.read:
    xor eax, eax 						; read(client, answer, 1)
    mov rdi, [client]
    mov rsi, answer
    mov edx, 1
    syscall
    cmp rax, -4                         ; EINTR
    je .read
    test rax, rax
    jle .disconnected
    mov al, [answer]
    or al, 0x20                         ; Приводим Y и N к нижнему регистру
    cmp al, 'y'
    je .yes
    cmp al, 'n'
    jne .repeat
    xor eax, eax
    jmp .done
.yes:
    mov eax, 1
    jmp .done
.disconnected:
    mov rax, -1
.done:
    add rsp, 8
    ret

; Сравнивает очки игрока с очками банкира и сообщает результат
send_result:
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

    mov rax, [player_sum]
    cmp rax, 21
    ja .bust
    cmp qword [dealer_sum], 21
    ja .dealer_bust
    cmp rax, [dealer_sum]
    ja .win
    jb .lose
    mov rsi, m_draw
    jmp send_str
.bust:
    mov rsi, m_bust
    jmp send_str
.dealer_bust:
    mov rsi, m_dbust
    jmp send_str
.win:
    mov rsi, m_win
    jmp send_str
.lose:
    mov rsi, m_lose
    jmp send_str

; Заполняет колоду из 36 карт и сбрасывает счётчик оставшихся карт
new_deck:
    xor rcx, rcx
    mov rbx, 9

.fill:
    mov rax, rcx
    xor rdx, rdx
    div rbx                             ; повторяем девять карт для каждой масти
    mov [deck + rcx], dl
    inc rcx
    cmp rcx, DECK_SIZE
    jb .fill
    mov qword [left], DECK_SIZE
    ret

; Выбирает случайную карту из оставшихся и убирает её из колоды
draw_card:
    mov rax, 0                          ; read(rfd, rnd, 8)
    mov rdi, [rfd]
    mov rsi, rnd
    mov rdx, 8
    syscall

    mov rax, [rnd]
    xor rdx, rdx
    div qword [left]                    ; получаем позицию в оставшейся колоде

    xor rax, rax
    mov al, [deck + rdx]
    mov rcx, [left]
    dec rcx
    mov [left], rcx
    mov bl, [deck + rcx]                ; ставим последнюю карту на место взятой
    mov [deck + rdx], bl
    ret

; Даёт игроку карту, начисляет очки и сообщает ему новую сумму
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
    mov rsi, m_sum
    call send_str
    mov rax, [player_sum]
    call send_num
    mov rsi, m_close
    call send_str
    ret

; Даёт банкиру карту и сообщает всем игрокам его новые очки
dealer_take:
    call draw_card
    mov r13, rax
    mov rsi, m_dcard
    call broadcast
    mov rsi, [card_names + r13*8]
    call broadcast
    xor rax, rax
	mov al, [card_values + r13]
    add [dealer_sum], rax
    mov rsi, m_sum
    call broadcast
    mov rax, [dealer_sum]
    mov rsi, numbuf
    call number_str
    call broadcast
    mov rsi, m_close
    jmp broadcast

; Отправляем одинаковое сообщение всем участникам партии
broadcast:
    push qword [client]                ; Сохраняем текущий сокет перед обходом участников
    push rsi                           ; Сохраняем адрес сообщения для каждого получателя
    push r12
    xor r12, r12
.next:
    mov rax, [sockets + r12*8]
    mov [client], rax
    mov rsi, [rsp + 8]
    call send_str
    inc r12
    cmp r12, [player_count]
    jb .next
    pop r12
    pop rsi
    pop qword [client]
    ret

; Отправляет строку через сокет текущего игрока
send_str:
    mov rax, rsi
    call len_str
    mov rdx, rax
    mov rdi, [client]
    mov r10d, MSG_NOSIGNAL              ; Отключение игрока не прерывает партию
    xor r8d, r8d
    xor r9d, r9d
.next:
    mov eax, 44                         ; sendto для подключённого TCP-сокета
    syscall
    cmp rax, -4                         ; EINTR
    je .next
    test rax, rax
    jle .done
    add rsi, rax
    sub rdx, rax                       ; Если отправилась часть строки, досылаем оставшиеся байты
    jnz .next
.done:
    ret

; Преобразует число из rax в строку и отправляет её текущему игроку
send_num:
    mov rsi, numbuf
    call number_str
    jmp send_str
