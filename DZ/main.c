
#include <stdio.h>

unsigned long *create_array(unsigned long n);
void fill_random(unsigned long *a, unsigned long n, unsigned long max);
unsigned long count_primes(unsigned long *a, unsigned long n);
unsigned long array_sum(unsigned long *a, unsigned long n);
void reverse_array(unsigned long *a, unsigned long n);
void free_array(void);

/* Свой буфер для stdin: иначе glibc выделил бы его через malloc,
 * а malloc тоже двигает границу кучи и мог бы задеть наш массив. */
static char in_buf[BUFSIZ];

static void print_array(const char *title, unsigned long *a, unsigned long n)
{
    printf("%s", title);
    for (unsigned long i = 0; i < n; i++)
        printf(" %lu", a[i]);
    printf("\n");
}

int main(void)
{
    setvbuf(stdin, in_buf, _IOFBF, sizeof in_buf);
    setvbuf(stdout, NULL, _IONBF, 0);     /* вывод без буфера: подсказки видны сразу */

    unsigned long n, max;

    printf("Размер массива: ");
    if (scanf("%lu", &n) != 1 || n == 0) {
        printf("Нужно положительное число\n");
        return 1;
    }
    printf("Максимальное значение элемента: ");
    if (scanf("%lu", &max) != 1 || max == 0) {
        printf("Нужно положительное число\n");
        return 1;
    }

    unsigned long *a = create_array(n);
    if (a == NULL) {
        printf("Не удалось выделить память\n");
        return 1;
    }
    printf("\nМассив из %lu элементов создан в куче по адресу %p\n", n, (void *)a);

    fill_random(a, n, max + 1);           /* числа от 0 до max включительно */
    print_array("Массив:          ", a, n);

    printf("Простых чисел:    %lu\n", count_primes(a, n));
    printf("Сумма элементов:  %lu\n", array_sum(a, n));

    reverse_array(a, n);
    print_array("После реверса:   ", a, n);

    free_array();
    printf("Память освобождена\n");
    return 0;
}
