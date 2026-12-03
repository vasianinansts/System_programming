#include <stdio.h>
#include <stdlib.h>

int main(int argc, char *argv[]) {
    if (argc < 4) {
        return 0;
    }

    long r8 = atol(argv[1]);
    long r9 = atol(argv[2]);
    long r10 = atol(argv[3]);

    if (r9 == 0 || r10 == 0) {
        return 1;
    }

    long result = (((((r8 / r9) - r8) + r10) / r10) * r9);

    printf("%ld\n", result);

    return 0;
}
