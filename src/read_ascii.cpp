#include <iostream>
#include <fstream>
#include <string>
#include <vector>
#include <sstream>
#include <chrono>
#include <thread>
#include <cmath>

using namespace std;

// MARK: split
inline vector<string> split(const string& s, char delimiter) {
    vector<string> tokens;
    string token;
    istringstream tokenStream(s);
    while (getline(tokenStream, token, delimiter))
        tokens.push_back(token);
    return tokens;
}


constexpr int FPS = 335;
const int waitTime = ceil(1000.0 / FPS);

// MARK: main
int main() {
    const string filename = "./frames_combined.bin";
    ifstream file(filename, ios::binary);
    if (!file.is_open()) {
        cerr << "Failed to open " << filename << "\n";
        return 1;
    }
    /*
    git filter-branch --force --index-filter "git rm -rf --cached --ignore-unmatch lib/opencv/build/x64/vc16/bin/opencv_world4120d.pdb lib/opencv/build/x64/vc16/bin/opencv_world4120d.dll" --prune-empty --tag-name-filter cat -- --all
    git filter-branch --force --index-filter "git rm -rf --cached --ignore-unmatch src/assets/Bad Apple.mp4" --prune-empty --tag-name-filter cat -- --all
    */

    // Read the first line as text
    string headerLine;
    getline(file, headerLine);
    auto parts = split(headerLine, ' ');
    if (parts.size() < 3) {
        cerr << "Invalid header format.\n";
        return 1;
    }

    const int width = stoi(parts[0]);
    const int height = stoi(parts[1]);
    const int frameCount = stoi(parts[2]);

    cout << "Width: " << width << " Height: " << height << " Frames: " << frameCount << "\n\n";

    // Compute how many chars per frame
    const size_t frameSize = static_cast<size_t>(width) * height;

    // Allocate a buffer once
    vector<char> frameBuffer(frameSize);

    // MARK: loop
    for (int frame = 0; frame < frameCount; ++frame) {
        std::cout << "\033[2J\033[1;1H"; // Clears screen and moves cursor to top-left
        file.read(frameBuffer.data(), frameSize);
        if (!file) {
            cerr << "Failed to read frame " << frame << "\n";
            break;
        }

        // Display frame
        for (int y = 0; y < height; ++y) {
            cout.write(frameBuffer.data() + y * width, width);
            cout << '\n';
        }

        // cout << "\nFrame " << frame + 1 << "/" << frameCount << "\n\n";
        // Optional: sleep between frames
        this_thread::sleep_for(chrono::milliseconds(waitTime));
    }

    file.close();
    return 0;
}
