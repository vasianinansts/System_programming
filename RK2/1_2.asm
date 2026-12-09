format ELF64
public _start

; Функции библиотеки ncurses
extrn initscr
extrn endwin
extrn noecho
extrn cbreak
extrn curs_set
extrn start_color
extrn use_default_colors
extrn init_pair
extrn stdscr
extrn getmaxx
extrn getmaxy
extrn erase
extrn move
extrn addch
extrn refresh
extrn nodelay
extrn getch

; Функции libc
extrn usleep
extrn time
extrn srand
extrn rand
extrn exit

COLOR_BLACK = 0
COLOR_CYAN = 6
COLOR_WHITE = 7
PAIR_WHITE = 0x100
PAIR_CYAN = 0x200
DELAY = 50000 ; Пауза между шагами в микросекундах
EXIT_KEY = 'o' ; Клавиша выхода

section '.bss' writeable

x rd 1
y rd 1
last_x rd 1
last_y rd 1

section '.data' writeable

color dd PAIR_WHITE

section '.text' executable

_start:
	; Включаем режим ncurses и неблокирующий ввод
	call initscr
	call cbreak
	call noecho
	xor edi, edi
	call curs_set ; Скрываем обычный курсор. Его заменит цветная клетка
	mov rdi, [stdscr]
	mov esi, 1
	call nodelay

	; Пары для белой и голубой клеток
	call start_color
	call use_default_colors ; Пустые клетки используют фон темы терминала
	mov edi, 1
	mov esi, COLOR_BLACK
	mov edx, COLOR_WHITE
	call init_pair
	mov edi, 2
	mov esi, COLOR_BLACK
	mov edx, COLOR_CYAN
	call init_pair

	; srand(time(NULL)) задаёт начальное состояние генератора случайных чисел
	xor edi, edi
	call time
	mov edi, eax
	call srand

	call screen_bounds
	mov eax, [last_x]
	shr eax, 1
	mov [x], eax
	mov eax, [last_y]
	shr eax, 1
	mov [y], eax

.draw:
	; Стираем предыдущую клетку и рисуем новую в позиции (y, x)
	call erase
	mov edi, [y]
	mov esi, [x]
	call move
	mov edi, [color]
	or edi, ' ' ; Цвет фона закрашивает клетку целиком
	call addch
	call refresh

	mov edi, DELAY
	call usleep
	call getch
	cmp eax, EXIT_KEY
	je .exit

.step:
	; Если окно уменьшилось, возвращаем координаты в новые границы
	call screen_bounds
	mov eax, [x]
	cmp eax, [last_x]
	cmova eax, [last_x]
	mov [x], eax
	mov eax, [y]
	cmp eax, [last_y]
	cmova eax, [last_y]
	mov [y], eax

	; Случайно выбираем одно из четырёх направлений
	; ecx и edx хранят пробные координаты, пока шаг не проверен
	call rand
	and eax, 3
	mov ecx, [x]
	mov edx, [y]
	cmp eax, 0
	je .left
	cmp eax, 1
	je .right
	cmp eax, 2
	je .up
	inc edx
	jmp .check
.left:
	dec ecx
	jmp .check
.right:
	inc ecx
	jmp .check
.up:
	dec edx

.check:
	; Беззнаковое сравнение также ловит -1 при шаге влево или вверх
	cmp ecx, [last_x]
	ja .draw
	cmp edx, [last_y]
	ja .draw
	mov [x], ecx
	mov [y], edx

	; Край экрана — первая или последняя строка либо столбец
	cmp ecx, 0
	je .collision
	cmp ecx, [last_x]
	je .collision
	cmp edx, 0
	je .collision
	cmp edx, [last_y]
	jne .draw

.collision:
	; Меняем цвет сразу после шага на край экрана
	xor dword [color], PAIR_WHITE xor PAIR_CYAN
	jmp .draw

.exit:
	call endwin
	xor edi, edi
	call exit

; getmaxx/getmaxy дают размеры окна. Последняя координата на один меньше
screen_bounds:
	sub rsp, 8
	mov rdi, [stdscr]
	call getmaxx
	dec eax
	mov [last_x], eax
	mov rdi, [stdscr]
	call getmaxy
	dec eax
	mov [last_y], eax
	add rsp, 8
	ret
