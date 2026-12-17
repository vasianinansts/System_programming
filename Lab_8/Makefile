#   make           - собрать все программы
#   make server    - собрать сервер игры
#   make client    - собрать клиент игры
#   make clean     - удалить результаты сборки
# Игра: в одном терминале ./server, в другом ./client

all: server client series

server.o: server.asm func.asm
	fasm server.asm server.o

server: server.o
	ld server.o -o server

client.o: client.asm func.asm
	fasm client.asm client.o

client: client.o
	ld client.o -o client

series.o: series.asm
	fasm series.asm series.o

series: series.o
	ld series.o -lc -lm -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o series

clean:
	rm -f *.o server client series

.PHONY: all clean
