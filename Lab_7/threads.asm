;; threads.asm - Лабораторная работа 7, задание 2, вариант 6
;; В куче (brk) создаётся массив из 613 случайных чисел от 0 до 999.
;; Четыре потока (clone) обрабатывают его одновременно:
;;   поток 1 - количество чисел, сумма цифр которых кратна 3;
;;   поток 2 - квантиль 0.75;
;;   поток 3 - количество простых чисел;
;;   поток 4 - среднее арифметическое, округлённое до целого.
;; Каждый поток печатает свой результат и завершается. Главный поток
;; ждёт, пока отработают все четыре, и завершает программу.

format ELF64

	public _start

	COUNT        = 613
	MAX_VALUE    = 1000          ; числа от 0 до MAX_VALUE-1
	THREADS      = 4
	STACK_SIZE   = 16384         ; стек каждого потока
	ARRAY_SIZE   = COUNT * 8     ; каждое число занимает 8 байт
	;; Номер квантиля 0.75 в отсортированном массиве (нумерация с 0):
	;; k = ceil(0.75 * COUNT) - 1. Для 613 чисел k = 459.
	QIDX         = (COUNT * 3 + 3) / 4 - 1
	;; CLONE_VM|CLONE_FS|CLONE_FILES|CLONE_SIGHAND|CLONE_PARENT|CLONE_THREAD|CLONE_IO
	THREAD_FLAGS = 2147585792

	section '.data' writeable

	urandom db "/dev/urandom", 0
	msg_1   db "Массив из ", 0
	msg_2   db " случайных чисел от 0 до 999 создан в куче", 0xa, 0
	msg_t1  db "Поток 1. Количество чисел, сумма цифр которых кратна 3: ", 0
	msg_t2  db "Поток 2. Квантиль 0.75: ", 0
	msg_t3  db "Поток 3. Количество простых чисел: ", 0
	msg_t4  db "Поток 4. Среднее арифметическое: ", 0
	msg_end db "Все потоки завершили работу", 0xa, 0
	msg_mem db "Не удалось выделить память", 0xa, 0
	done    db 0, 0, 0, 0    ; поток i ставит done[i-1] = 1, когда закончил

	section '.bss' writeable

	array  rq 1              ; адрес массива в куче
	sorted rq 1              ; адрес копии массива для сортировки
	stacks rq 1              ; адрес стеков потоков
	numbuf rb 32
	;; У каждого потока свой буфер для строки результата,
	;; иначе потоки испортили бы строки друг другу
	buf_1  rb 200
	buf_2  rb 200
	buf_3  rb 200
	buf_4  rb 200

	section '.text' executable

_start:
	;; Память в куче: массив | копия массива | 4 стека
	mov rax, 12              ; brk(0) - текущая граница кучи
	xor rdi, rdi
	syscall
	mov [array], rax
	mov rbx, rax
	add rbx, ARRAY_SIZE
	mov [sorted], rbx
	add rbx, ARRAY_SIZE
	mov [stacks], rbx
	add rbx, THREADS * STACK_SIZE
	mov rdi, rbx             ; brk(новая граница)
	mov rax, 12
	syscall
	cmp rax, rbx
	jb mem_error             ; граница не сдвинулась - памяти нет

	;; Заполняем массив случайными байтами из /dev/urandom
	mov rax, 2               ; open("/dev/urandom", O_RDONLY)
	mov rdi, urandom
	xor rsi, rsi
	syscall
	mov r15, rax
	xor rax, rax             ; read(fd, array, ARRAY_SIZE)
	mov rdi, r15
	mov rsi, [array]
	mov rdx, ARRAY_SIZE
	syscall
	mov rax, 3               ; close(fd)
	mov rdi, r15
	syscall

	;; Приводим каждое число к диапазону 0..999: остаток от деления
	mov rsi, [array]
	xor rcx, rcx
	mov rbx, MAX_VALUE
.mod:
	mov rax, [rsi + rcx*8]
	xor rdx, rdx
	div rbx
	mov [rsi + rcx*8], rdx
	inc rcx
	cmp rcx, COUNT
	jb .mod

	mov rsi, msg_1
	call print_str
	mov rax, COUNT
	mov rsi, numbuf
	call number_str
	call print_str
	mov rsi, msg_2
	call print_str

	;; Запускаем потоки. Вершина стека потока = начало его стека + размер,
	;; потому что стек растёт вниз. В новом потоке clone возвращает 0.
	mov rbx, [stacks]
	add rbx, STACK_SIZE
	mov rsi, rbx
	mov rdi, THREAD_FLAGS
	mov rax, 56
	syscall
	cmp rax, 0
	je thread_1

	add rbx, STACK_SIZE
	mov rsi, rbx
	mov rdi, THREAD_FLAGS
	mov rax, 56
	syscall
	cmp rax, 0
	je thread_2

	add rbx, STACK_SIZE
	mov rsi, rbx
	mov rdi, THREAD_FLAGS
	mov rax, 56
	syscall
	cmp rax, 0
	je thread_3

	add rbx, STACK_SIZE
	mov rsi, rbx
	mov rdi, THREAD_FLAGS
	mov rax, 56
	syscall
	cmp rax, 0
	je thread_4

	;; Главный поток ждёт, пока все четыре флага done станут равны 1
wait_all:
	mov al, [done]
	and al, [done + 1]
	and al, [done + 2]
	and al, [done + 3]
	cmp al, 1
	jne wait_all

	mov rsi, msg_end
	call print_str
	call exit

mem_error:
	mov rsi, msg_mem
	call print_str
	call exit

;; Поток 1: количество чисел, сумма цифр которых кратна 3
thread_1:
	mov rsi, [array]
	xor rcx, rcx             ; номер элемента
	xor r8, r8               ; счётчик
	mov rbx, 10
.next:
	;; Сумма цифр: берём остатки от деления на 10
	mov rax, [rsi + rcx*8]
	xor r9, r9
.digits:
	xor rdx, rdx
	div rbx
	add r9, rdx
	cmp rax, 0
	jne .digits
	;; Делится ли сумма на 3
	mov rax, r9
	xor rdx, rdx
	mov r10, 3
	div r10
	cmp rdx, 0
	jne .skip
	inc r8
.skip:
	inc rcx
	cmp rcx, COUNT
	jb .next

	mov rax, r8
	mov rdi, msg_t1
	mov rsi, buf_1
	call print_line
	mov byte [done], 1
	call exit                ; syscall 60 завершает только этот поток

;; Поток 2: квантиль 0.75
;; Сортируем копию массива (оригинал в это время читают другие потоки)
;; и берём элемент с номером QIDX.
thread_2:
	mov rsi, [array]
	mov rdi, [sorted]
	xor rcx, rcx
.copy:
	mov rax, [rsi + rcx*8]
	mov [rdi + rcx*8], rax
	inc rcx
	cmp rcx, COUNT
	jb .copy

	;; Сортировка вставками: каждый элемент сдвигаем влево,
	;; пока слева стоят большие числа
	mov rcx, 1
.outer:
	cmp rcx, COUNT
	jae .sorted
	mov rax, [rdi + rcx*8]   ; вставляемый элемент
	mov rdx, rcx             ; место для вставки
.inner:
	cmp rdx, 0
	je .insert
	mov r8, [rdi + rdx*8 - 8]
	cmp r8, rax
	jbe .insert              ; слева число не больше - место найдено
	mov [rdi + rdx*8], r8    ; сдвигаем большее число вправо
	dec rdx
	jmp .inner
.insert:
	mov [rdi + rdx*8], rax
	inc rcx
	jmp .outer
.sorted:
	mov rax, [rdi + QIDX*8]
	mov rdi, msg_t2
	mov rsi, buf_2
	call print_line
	mov byte [done + 1], 1
	call exit

;; Поток 3: количество простых чисел.
;; Перебираем делители d = 2, 3, ... пока d*d <= x.
thread_3:
	mov rsi, [array]
	xor rcx, rcx
	xor r8, r8               ; счётчик простых
.next:
	mov r9, [rsi + rcx*8]    ; проверяемое число x
	cmp r9, 2
	jb .skip                 ; 0 и 1 не простые
	mov r10, 2               ; делитель d
.try:
	mov rax, r10
	mul r10                  ; rax = d*d
	cmp rax, r9
	ja .prime                ; d*d > x - делителей нет
	mov rax, r9
	xor rdx, rdx
	div r10
	cmp rdx, 0
	je .skip                 ; разделилось - число составное
	inc r10
	jmp .try
.prime:
	inc r8
.skip:
	inc rcx
	cmp rcx, COUNT
	jb .next

	mov rax, r8
	mov rdi, msg_t3
	mov rsi, buf_3
	call print_line
	mov byte [done + 2], 1
	call exit

;; Поток 4: среднее арифметическое, округлённое до целого.
;; Округление: (сумма + COUNT/2) / COUNT
thread_4:
	mov rsi, [array]
	xor rcx, rcx
	xor rax, rax
.sum:
	add rax, [rsi + rcx*8]
	inc rcx
	cmp rcx, COUNT
	jb .sum
	add rax, COUNT / 2
	xor rdx, rdx
	mov rbx, COUNT
	div rbx

	mov rdi, msg_t4
	mov rsi, buf_4
	call print_line
	mov byte [done + 3], 1
	call exit

;; print_line - собирает в буфере строку "текст число\n" и печатает её
;; одним вызовом write, чтобы строки разных потоков не перемешались.
;; вход: rdi - текст, rax - число, rsi - буфер потока
print_line:
	push rax
	xor rcx, rcx
.copy:
	mov dl, [rdi + rcx]      ; копируем текст в буфер
	cmp dl, 0
	je .number
	mov [rsi + rcx], dl
	inc rcx
	jmp .copy
.number:
	pop rax
	push rsi
	add rsi, rcx             ; число пишем сразу после текста
	call number_str
	mov rax, rsi
	call len_str
	add rsi, rax             ; конец строки
	mov byte [rsi], 0xa
	mov byte [rsi + 1], 0
	pop rsi
	call print_str
	ret

	include 'func.asm'
