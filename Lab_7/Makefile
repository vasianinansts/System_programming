#   make          - собрать обе программы
#   make run_1    - запустить задание 1 (запуск программ)
#   make run_2    - запустить задание 2 (потоки)
#   make clean    - удалить результаты сборки

all: launcher threads

launcher.o: launcher.asm func.asm
	fasm launcher.asm launcher.o

launcher: launcher.o
	ld launcher.o -o launcher

threads.o: threads.asm func.asm
	fasm threads.asm threads.o

threads: threads.o
	ld threads.o -o threads

run_1: launcher
	./launcher

run_2: threads
	./threads

clean:
	rm -f *.o launcher threads

.PHONY: all run_1 run_2 clean
