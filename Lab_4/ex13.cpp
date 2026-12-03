
#include <iostream>

int main() {
    long long n;

    std::cout << "Enter n: ";
    std::cin >> n;

    for (long long i = 10; i <= n; i++) {
        int last = i % 10;
        int previous = (i / 10) % 10;

        if (last == 0 || previous == 0) {
            continue;
        }

        if (i % last == 0 && i % previous == 0) {
            std::cout << i << std::endl;
        }
    }

    return 0;
}
