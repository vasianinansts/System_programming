
#include <iostream>
#include <string>

int main() {
    std::string password;
    std::string input;

    std::cout << "Установите пароль: ";
    std::getline(std::cin, password);

    while (password.empty()) {
        std::cout << "Установите пароль: ";
        std::getline(std::cin, password);
    }

    for (int attempts = 5; attempts > 0; attempts--) {
        std::cout << "Пароль: ";
        std::getline(std::cin, input);

        if (input == password) {
            std::cout << "Вошли" << std::endl;
            return 0;
        }

        std::cout << "Неверный пароль" << std::endl;
    }

    std::cout << "Неудача" << std::endl;

    return 0;
}
