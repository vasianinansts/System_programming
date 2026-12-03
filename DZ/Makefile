CC     = gcc
CFLAGS = -Wall -O0
TARGET = myprog

all: $(TARGET)

array.o: array.asm
	fasm array.asm array.o

main.o: main.c
	$(CC) $(CFLAGS) -c main.c -o main.o

$(TARGET): main.o array.o
	$(CC) main.o array.o -o $(TARGET) -no-pie

run: $(TARGET)
	./$(TARGET)

clean:
	rm -f *.o $(TARGET)

.PHONY: all run clean
