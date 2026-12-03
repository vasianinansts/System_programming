
#include <iostream>

int main() {
    long long n;
    std::cout << "Enter n: ";
    std::cin >> n;

    long long sum = 0;

    for (long long i = 1; i <= n; i++) {
        long long square = i * i;

        if (i % 2 == 1) {
            sum += square;
        } else {
            sum -= square;
        }
    }

    std::cout << "S = " << sum << std::endl;

    return 0;
}
