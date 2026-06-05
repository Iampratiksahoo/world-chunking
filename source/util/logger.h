#include <cstdarg>
#include <cstdio>
#include <chrono>
#include <ctime>
#include <iomanip>
#include <iostream>

#define WC_LOG(logFormat, ...)			util::print(util::log_type::LOG, logFormat, ##__VA_ARGS__)
#define WC_NOTICE(logFormat, ...)		util::print(util::log_type::HIGHLIGHT, logFormat, ##__VA_ARGS__)
#define WC_WARN(logFormat, ...)			util::print(util::log_type::WARNING, logFormat, ##__VA_ARGS__)
#define WC_SUCCESS(logFormat, ...)		util::print(util::log_type::SUCCESS, logFormat, ##__VA_ARGS__)
#define WC_ERROR(logFormat, ...)		util::print(util::log_type::ERROR, logFormat, ##__VA_ARGS__)

namespace util
{
    enum log_type
    {
        LOG = 37,       // WHITE
        HIGHLIGHT = 34, // BLUE 
        WARNING = 33,   // YELLOW 
        SUCCESS = 32,   // GREEN 
        ERROR = 31,     // RED
    };

    void set_color(int color)
    {
        std::cout << "\033[" << color << "m";
    }

    void reset_color()
    {
        std::cout << "\033[" << 0 << "m";
    }

    void print (log_type type, const char* format, ...)
    {
        // Get current time
        auto now = std::chrono::system_clock::now();
        std::time_t now_time = std::chrono::system_clock::to_time_t(now);
        std::tm local_time;

#ifdef _WIN32
        localtime_s(&local_time, &now_time);
#else
        localtime_r(&now_time, &local_time); // Use localtime_r for POSIX systems
#endif

        va_list args;
        va_start(args, format);

        // set the color of the text in the console
        set_color((int)type);

        // print the time
        std::cout << "[" << std::put_time(&local_time, "%d-%m-%Y %H:%M:%S") << "] ";

        // Use vprintf to print formatted output
        vprintf(format, args);

        // Add a new Line
        printf("\n");

        // reset the console color
        reset_color();

        va_end(args);
    }

};