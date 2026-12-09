; Завершает текущий поток системным вызовом exit с кодом 0.
exit:
	mov rax, 0x3c
	mov rdi, 0
	syscall

; Выводит строку в стандартный вывод.
; Вход: rsi — адрес строки, заканчивающейся нулевым байтом.
print_str:
	push rax
	push rdi
	push rdx
	push rcx
	mov rax, rsi ; Передаём адрес строки в len_str.
	call len_str ; Получаем длину строки в rax.
	mov rdx, rax ; Передаём длину в системный вызов write.
	mov rax, 1
	mov rdi, 1
	syscall
	pop rcx
	pop rdx
	pop rdi
	pop rax
	ret

; Выводит перевод строки. Байт 0x0A передаётся в write со стека.
new_line:
	push rax
	push rdi
	push rsi
	push rdx
	push rcx
	mov rax, 0xA
	push rax
	mov rdi, 1
	mov rsi, rsp
	mov rdx, 1
	mov rax, 1
	syscall
	pop rax
	pop rcx
	pop rdx
	pop rsi
	pop rdi
	pop rax
	ret

; Считает байты строки до первого нулевого байта.
; Вход: rax — адрес начала строки.
; Выход: rax — длина строки без завершающего нуля.
len_str:
	push rdx
	mov rdx, rax ; Запоминаем адрес начала строки.
.iter:
	cmp byte [rax], 0
	je .next
	inc rax ; Переходим к следующему байту.
	jmp .iter
.next:
	sub rax, rdx ; Из адреса нулевого байта вычитаем начальный адрес.
	pop rdx
	ret

; Преобразует беззнаковое число в десятичную строку.
; Вход: rax — число, rsi — адрес буфера для записи строки.
; Записывает цифры справа налево во временный буфер, затем копирует строку в rsi.
number_str:
	push rbx
	push rcx
	push rdx
	sub rsp, 21 ; До 20 цифр и завершающий нулевой байт.
	mov rcx, rsp
	add rcx, 20
	mov byte [rcx], 0
	mov rbx, 10
.digits:
	xor rdx, rdx
	div rbx
	add dl, '0'
	dec rcx
	mov byte [rcx], dl
	test rax, rax
	jnz .digits

	xor rdx, rdx
.copy:
	mov al, [rcx + rdx]
	mov byte [rsi + rdx], al
	inc rdx
	test al, al
	jnz .copy

	add rsp, 21
	pop rdx
	pop rcx
	pop rbx
	ret
