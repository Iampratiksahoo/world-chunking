#include <fstream>
#include <sstream>
#include <string>
#include "logger.h"

namespace util
{
    std::string load_file_from_path(const char* path)
    {
        // string to store the actual loaded file data 
        std::string loadedFile;
    
        try
        {
            std::ifstream file(path);
            if (!file.is_open()) 
            {
                throw std::ifstream::failure("File not found or cannot be opened.");
            }
    
            std::stringstream fileStream;
    
            fileStream << file.rdbuf();
            file.close();
    
            loadedFile = fileStream.str();
            WC_SUCCESS("FileHandler::Successfully loaded file from path: %s", path);
        }
        catch (std::ifstream::failure& e)
        {
            WC_ERROR("FileHandler::Failed to load file from path '%s' | Error: %s", path, e.what());
        }
    
        return loadedFile;
    }
}
