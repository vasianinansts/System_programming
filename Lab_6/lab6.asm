format ELF64

public _start

; Функции библиотеки ncurses
extrn initscr
extrn start_color
extrn init_pair
extrn noecho
extrn nodelay
extrn stdscr
extrn getmaxx
extrn getmaxy
extrn move
extrn addch
extrn refresh
extrn getch
extrn endwin
; Функции libc
extrn usleep
extrn exit

EXIT_KEY    = 'o'        ; клавиша выхода
SPEED_KEY   = 'w'        ; клавиша смены скорости
COLOR_CYAN  = 6          ; номера цветов в ncurses
COLOR_WHITE = 7
SLOW        = 50000      ; задержки в микросекундах
FAST        = 5000

section '.bss' writeable

xmax      dq ?           ; ширина экрана в знакоместах
ymax      dq ?           ; высота экрана
x         dq ?           ; текущий столбец
y         dq ?           ; текущая строка
dir       dq ?           ; направление: -1 вверх, +1 вниз

section '.data' writeable

color     dq 0x100       ; COLOR_PAIR(1) - белый, 0x200 - COLOR_PAIR(2) - голубой
delay     dq SLOW        ; текущая задержка

section '.text' executable

_start:
	; Включаем режим ncurses
	call initscr
	call start_color
	call noecho              ; не показывать нажатые клавиши
	mov rdi, [stdscr]
	mov rsi, 1
	call nodelay             ; nodelay(stdscr, 1): getch не ждёт нажатия

	; Цветовые пары: init_pair(номер, цвет текста, цвет фона).
	; Текст и фон одного цвета, поэтому клетка закрашивается целиком.
	mov rdi, 1
	mov rsi, COLOR_WHITE
	mov rdx, COLOR_WHITE
	call init_pair
	mov rdi, 2
	mov rsi, COLOR_CYAN
	mov rdx, COLOR_CYAN
	call init_pair

	; Узнаём размеры экрана
	mov rdi, [stdscr]
	call getmaxx
	mov [xmax], rax
	mov rdi, [stdscr]
	call getmaxy
	mov [ymax], rax

; Начальная позиция: правый нижний угол, движение вверх
.start:
	mov rax, [xmax]
	dec rax                  ; последний столбец = xmax - 1
	mov [x], rax
	mov rax, [ymax]
	dec rax                  ; последняя строка = ymax - 1
	mov [y], rax
	mov qword [dir], -1

; Главный цикл: нарисовать клетку, подождать, проверить клавиши, сделать шаг
.draw:
	; Рисуем след: пробел, у которого цвет фона задан палитрой
	mov rdi, [y]
	mov rsi, [x]
	call move                ; move(y, x)
	mov rdi, [color]
	or rdi, ' '              ; символ = ' ' | COLOR_PAIR(n)
	call addch

	; addch сдвигает курсор вправо - возвращаем его на текущую клетку,
	; чтобы курсор был виден на конце следа
	mov rdi, [y]
	mov rsi, [x]
	call move
	call refresh             ; вывести изменения на экран

	mov rdi, [delay]
	call usleep              ; пауза перед следующим шагом

	; Проверяем нажатую клавишу (если ничего не нажато, getch вернёт -1)
	call getch
	cmp eax, EXIT_KEY
	je .exit
	cmp eax, SPEED_KEY
	jne .step

    mov rax, [delay]
    cmp rax, FAST
    jbe .reset_delay
    sub rax, 5000
    jmp .set_delay

.reset_delay:
    mov rax, SLOW

.set_delay:
    mov [delay], rax

; Шаг по вертикали: y = y + dir
.step:
	mov rax, [y]
	add rax, [dir]
	js .next_col             ; y < 0 - вышли за верхний край
	cmp rax, [ymax]
	jge .next_col            ; y >= ymax - вышли за нижний край
	mov [y], rax             ; шаг в пределах экрана - сохраняем
	jmp .draw

.next_col:
	; Дошли до края столбца: меняем направление на противоположное
	; и переходим на столбец левее (строка остаётся той же)
	neg qword [dir]
	dec qword [x]
	jns .draw                ; x >= 0 - продолжаем

	; Экран заполнен: меняем цвет и начинаем сначала.
	; xor с 0x300 переключает палитру: 0x100 <-> 0x200
	xor qword [color], 0x300
	jmp .start

; Выход: вернуть терминал в обычный режим и завершить программу
.exit:
	call endwin
	xor rdi, rdi             ; код возврата 0
	call exit
