;1/4 * ln((1+x)/(1-x)) + 1/2 * arctg(x) = x + x^5/5 + x^9/9 + ... 
;+ x^(4n+1)/(4n+1) + ...,  |x| < 1
;
; Для нескольких x и точностей eps считаем, сколько членов ряда нужно,
; чтобы сумма отличалась от точного значения меньше чем на eps.
; Ряд считается на математическом сопроцессоре (FPU), точное значение -
; через функции log и atan библиотеки math (как sqrt в лекции 14).

format ELF64

	public _start

	extrn printf
	extrn log
	extrn atan
	extrn exit

	NX        = 7            ; количество значений x
	MAX_TERMS = 1000000      ; защита от бесконечного цикла

	section '.data' writeable

	xs      dq 0.1, 0.3, 0.5, 0.7, 0.9, 0.99, -0.5
	epss    dq 1.0e-3, 1.0e-6, 1.0e-9, 1.0e-13
	NE = ($ - epss) / 8     ; Количество значений точности
	digits  dd 3, 6, 9, 13     ; Число знаков после запятой для каждой точности
	assert ($ - digits) / 4 = NE
	one     dq 1.0
	half    dq 0.5
	quarter dq 0.25
	zero    dq 0.0

	head    db "     x    точное значение        сумма ряда             точность   членов ряда", 0xa, 0
	line    db 0xa, 0
	row     db "%6.2f   %16.12f   %24.*f   %8.0e   %11ld", 0xa, 0
	row_limit db "%6.2f   %16.12f   %24.*f   %8.0e   %11ld   точность не достигнута", 0xa, 0

	section '.bss' writeable

	x      rq 1              ; текущее x
	x4     rq 1              ; x^4 - множитель между соседними членами
	f      rq 1              ; точное значение
	eps    rq 1              ; текущая точность
	s      rq 1              ; частичная сумма ряда
	p      rq 1              ; текущая степень x^(4n+1)
	denom  rq 1              ; знаменатель 4n+1 (целое)
	denomf rq 1              ; он же как вещественное число
	tmp    rq 1

	section '.text' executable

_start:
	finit                    ; инициализация сопроцессора

	mov rdi, head
	xor rax, rax             ; printf без вещественных аргументов
	call printf
	mov rdi, line
	xor rax, rax
	call printf

	xor r12, r12             ; номер x
x_loop:
	mov rax, [xs + r12*8]
	mov [x], rax

	; Точное значение f = ln((1+x)/(1-x))/4 + arctg(x)/2
	fld qword [one]
	fsub qword [x]
	fstp qword [tmp]         ; tmp = 1 - x
	fld qword [one]
	fadd qword [x]
	fdiv qword [tmp]
	fstp qword [tmp]         ; tmp = (1 + x)/(1 - x)

	movq xmm0, [tmp]         ; вещественный аргумент передаётся в xmm0
	call log
	movq [tmp], xmm0         ; tmp = ln((1+x)/(1-x))
	movq xmm0, [x]
	call atan
	movq [f], xmm0           ; f = arctg(x)

	fld qword [f]
	fmul qword [half]
	fstp qword [f]           ; f = arctg(x)/2
	fld qword [tmp]
	fmul qword [quarter]
	fadd qword [f]
	fstp qword [f]           ; f = ln(...)/4 + arctg(x)/2

	; x^4: каждый следующий член ряда содержит степень x на 4 больше
	fld qword [x]
	fmul qword [x]
	fstp qword [x4]
	fld qword [x4]
	fmul qword [x4]
	fstp qword [x4]

	xor r13, r13             ; номер точности
eps_loop:
	mov rax, [epss + r13*8]
	mov [eps], rax

	; s = 0, p = x, n = 0
	mov rax, [zero]
	mov [s], rax
	mov rax, [x]
	mov [p], rax
	xor r14, r14             ; r14 - количество взятых членов

term_loop:
	; Очередной член ряда: x^(4n+1) / (4n+1)
	mov rax, r14
	shl rax, 2
	inc rax
	mov [denom], rax
	fild qword [denom]       ; целое 4n+1 -> вещественное
	fstp qword [denomf]
	fld qword [p]
	fdiv qword [denomf]
	fadd qword [s]
	fstp qword [s]           ; s = s + x^(4n+1)/(4n+1)
	inc r14

	fld qword [p]
	fmul qword [x4]
	fstp qword [p]           ; следующая степень: p = p * x^4

	; Проверка точности: |s - f| - eps < 0 ?
	fld qword [s]
	fsub qword [f]
	fabs
	fsub qword [eps]
	fstp qword [tmp]
	; По стандарту IEEE 754 старший бит числа - знак. Если в памяти
	; лежит отрицательное число, то как целое оно тоже отрицательно.
	mov rax, [tmp]
	test rax, rax
	js found                 ; |s - f| < eps - точность достигнута

	cmp r14, MAX_TERMS
	jb term_loop
	mov rdi, row_limit
	jmp print_row

found:
	mov rdi, row
print_row:
	; printf(формат, x, f, знаки после запятой, сумма, eps, количество членов)
	movq xmm0, [x]
	movq xmm1, [f]
	mov esi, [digits + r13*4]
	movq xmm2, [s]
	movq xmm3, [eps]
	mov rdx, r14
	mov eax, 4               ; используется 4 регистра xmm
	call printf

	inc r13
	cmp r13, NE
	jb eps_loop

	mov rdi, line
	xor rax, rax
	call printf

	inc r12
	cmp r12, NX
	jb x_loop

	; exit из libc, а не системный вызов: он сбрасывает буфер printf
	xor rdi, rdi
	call exit
