//| MARK: INIT
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"
#include "opencv2/opencv.hpp"

#include <filesystem>
#include <iostream>
#include <cstdint>
#include <cassert>
#include <vector>
#include <iomanip>

namespace fs = std::filesystem;
using namespace std;

// Optional debug preview toggle
constexpr bool ENABLE_PREVIEW = false;

//| MARK: RGB STRUCT
struct RGB_Color {
    unsigned char r, g, b, a;
    RGB_Color() : r(0), g(0), b(0), a(0) {};
};

//| MARK: ENUMS
enum CharTile : uint16_t {
    None = 0,
    TopLeft_char = 1 << 0,
    Top_char = 1 << 1,
    TopRight_char = 1 << 2,
    Left_char = 1 << 3,
    Middle_char = 1 << 4,
    Right_char = 1 << 5,
    BottomLeft_char = 1 << 6,
    Bottom_char = 1 << 7,
    BottomRight_char = 1 << 8,
};

//| MARK: HELPERS
__device__ __host__ constexpr inline bool valueOnlyContains(uint16_t val, uint16_t mask) noexcept {
    return !(val & ~mask);
}

__device__ __host__ constexpr inline bool tileFitsExactly(uint16_t chars, uint16_t mask) noexcept {
    return (chars & mask) == mask && valueOnlyContains(chars, mask);
}
__device__ __host__ constexpr inline bool tileFitsLoosely(uint16_t chars, uint16_t mask) noexcept {
    return chars & mask && valueOnlyContains(chars, mask);
}

__device__ __host__ constexpr inline bool charToBool(char c) noexcept {
    return c == '1';
}

__forceinline__ __device__ __host__ inline bool getChar(const char* pixels, int xx, int yy, int width, int height) noexcept {
    return (xx < 0 || xx >= width || yy < 0 || yy >= height) ? false : pixels[yy * width + xx] == '1';
}

//| MARK: TILE CHARACTER
__device__ __host__ constexpr inline char tileMiddleCharacter(
    bool topLeft, bool top, bool topRight,
    bool left, bool self, bool right,
    bool bottomLeft, bool bottom, bool bottomRight
) {
    if (!self) return ' ';
    constexpr uint16_t allChars = TopLeft_char | Top_char | TopRight_char | Left_char | Middle_char | Right_char | BottomLeft_char | Bottom_char | BottomRight_char;

    constexpr uint16_t plusMask = Top_char | Left_char | Right_char | Bottom_char | Middle_char;
    constexpr uint16_t minusMask = Left_char | Right_char;
    constexpr uint16_t barMask_1 = Top_char | Bottom_char;
    constexpr uint16_t barMask_2 = allChars & ~Left_char;
    constexpr uint16_t barMask_3 = allChars & ~Right_char;
    constexpr uint16_t barMask_4 = allChars & ~(Right_char | TopRight_char);
    constexpr uint16_t barMask_5 = allChars & ~(Left_char | TopLeft_char);
    constexpr uint16_t barMask_6 = allChars & ~(Left_char | BottomLeft_char);
    constexpr uint16_t barMask_7 = allChars & ~(Right_char | BottomRight_char);
    constexpr uint16_t barMask_8 = allChars & ~(Right_char | BottomRight_char | TopRight_char);
    constexpr uint16_t barMask_9 = allChars & ~(Left_char | BottomLeft_char | TopLeft_char);
    constexpr uint16_t xMask = TopLeft_char | TopRight_char | BottomLeft_char | BottomRight_char | Middle_char;
    constexpr uint16_t lMask = Left_char | Bottom_char | Middle_char;
    constexpr uint16_t backslashMask_1 = Left_char | BottomLeft_char | Bottom_char | Middle_char;
    constexpr uint16_t backslashMask_2 = Top_char | TopRight_char | Right_char | Middle_char;
    constexpr uint16_t backslashMask_3 = TopLeft_char | BottomRight_char | Middle_char;
    constexpr uint16_t backslashMask_4 = Top_char | TopLeft_char | TopRight_char | Right_char | Middle_char;
    constexpr uint16_t backslashMask_5 = Bottom_char | Left_char | BottomLeft_char | BottomRight_char | Middle_char;
    constexpr uint16_t backslashMask_6 = Top_char | TopRight_char | Right_char | BottomRight_char | Middle_char;
    constexpr uint16_t backslashMask_7 = TopLeft_char | Left_char | BottomLeft_char | Bottom_char | Middle_char;

    constexpr uint16_t forwardslashMask_1 = Top_char | TopLeft_char | Left_char | Middle_char;
    constexpr uint16_t forwardslashMask_2 = Bottom_char | BottomRight_char | Right_char | Middle_char;
    constexpr uint16_t forwardslashMask_3 = TopRight_char | BottomLeft_char | Middle_char;
    constexpr uint16_t forwardslashMask_4 = Top_char | Left_char | TopLeft_char | TopRight_char | Middle_char;
    constexpr uint16_t forwardslashMask_5 = Bottom_char | BottomLeft_char | BottomRight_char | Right_char | Middle_char;
    constexpr uint16_t forwardslashMask_6 = Bottom_char | BottomRight_char | Right_char | TopRight_char | Middle_char;
    constexpr uint16_t forwardslashMask_7 = Top_char | TopLeft_char | Left_char | BottomLeft_char | Middle_char;
    constexpr uint16_t oMask = Middle_char;
    constexpr uint16_t carrotMask = BottomLeft_char | BottomRight_char | Middle_char;
    constexpr uint16_t vMask = TopLeft_char | TopRight_char | Middle_char;
    constexpr uint16_t underscoreMask_1 = BottomRight_char | Bottom_char | BottomLeft_char | Middle_char;
    constexpr uint16_t underscoreMask_2 = allChars & ~Bottom_char;
    constexpr uint16_t underscoreMask_3 = allChars & ~(Bottom_char | BottomLeft_char);
    constexpr uint16_t underscoreMask_4 = allChars & ~(Bottom_char | BottomRight_char);
    constexpr uint16_t underscoreMask_5 = allChars & ~(Bottom_char | BottomLeft_char | BottomRight_char);
    constexpr uint16_t equalsMask = TopRight_char | Top_char | TopLeft_char | Middle_char;
    constexpr uint16_t opening_bracketMask = Right_char | TopRight_char | BottomRight_char | Middle_char;
    constexpr uint16_t closing_bracketMask = Left_char | TopLeft_char | BottomLeft_char | Middle_char;
    constexpr uint16_t hMask = Left_char | TopLeft_char | BottomLeft_char | Right_char | TopRight_char | BottomRight_char | Middle_char;

    const uint16_t characters = 0
        | (TopLeft_char * topLeft)
        | (Top_char * top)
        | (TopRight_char * topRight)
        | (Left_char * left)
        | (Middle_char * self)
        | (Right_char * right)
        | (BottomLeft_char * bottomLeft)
        | (Bottom_char * bottom)
        | (BottomRight_char * bottomRight);

    if (tileFitsExactly(characters, plusMask)) return '+';
    if (tileFitsLoosely(characters, minusMask)) return '-';
    if (tileFitsExactly(characters, xMask)) return 'X';
    if (tileFitsExactly(characters, lMask)) return 'L';
    if (tileFitsLoosely(characters, oMask)) return 'o';
    if (tileFitsExactly(characters, barMask_1)) return '|';
    if (tileFitsExactly(characters, barMask_2)) return '|';
    if (tileFitsExactly(characters, barMask_3)) return '|';
    if (tileFitsExactly(characters, barMask_4)) return '|';
    if (tileFitsExactly(characters, barMask_5)) return '|';
    if (tileFitsExactly(characters, barMask_6)) return '|';
    if (tileFitsExactly(characters, barMask_7)) return '|';
    if (tileFitsExactly(characters, barMask_8)) return '|';
    if (tileFitsExactly(characters, barMask_9)) return '|';
    if (tileFitsLoosely(characters, underscoreMask_1)) return '_';
    if (tileFitsExactly(characters, underscoreMask_2)) return '_';
    if (tileFitsExactly(characters, underscoreMask_3)) return '_';
    if (tileFitsExactly(characters, underscoreMask_4)) return '_';
    if (tileFitsExactly(characters, underscoreMask_5)) return '_';
    if (tileFitsLoosely(characters, equalsMask)) return '=';
    if (tileFitsExactly(characters, backslashMask_1)) return '\\';
    if (tileFitsExactly(characters, backslashMask_2)) return '\\';
    if (tileFitsExactly(characters, backslashMask_2)) return '\\';
    if (tileFitsExactly(characters, backslashMask_4)) return '\\';
    if (tileFitsExactly(characters, backslashMask_5)) return '\\';
    if (tileFitsExactly(characters, backslashMask_6)) return '\\';
    if (tileFitsExactly(characters, backslashMask_7)) return '\\';
    if (tileFitsExactly(characters, forwardslashMask_1)) return '/';
    if (tileFitsExactly(characters, forwardslashMask_2)) return '/';
    if (tileFitsLoosely(characters, forwardslashMask_3)) return '/';
    if (tileFitsExactly(characters, forwardslashMask_4)) return '/';
    if (tileFitsExactly(characters, forwardslashMask_5)) return '/';
    if (tileFitsExactly(characters, forwardslashMask_6)) return '/';
    if (tileFitsExactly(characters, forwardslashMask_7)) return '/';
    if (tileFitsExactly(characters, carrotMask)) return '^';
    if (tileFitsExactly(characters, vMask)) return 'V';
    if (tileFitsExactly(characters, barMask_2)) return 'E';
    if (tileFitsLoosely(characters, opening_bracketMask)) return '[';
    if (tileFitsLoosely(characters, closing_bracketMask)) return ']';
    if (tileFitsExactly(characters, hMask)) return 'H';
    return '#';
}

//| MARK: KERNELS
__global__ void GPU_processFrame(const RGB_Color* inputPixels, char* outputText, int imageWidth, int imageHeight) {
    extern __shared__ int totalBrightPixels[];
    int* total = totalBrightPixels;
    const int x = blockIdx.x * blockDim.x + threadIdx.x;
    const int y = blockIdx.y * blockDim.y + threadIdx.y;

    if (threadIdx.x == 0 && threadIdx.y == 0) *total = 0;
    __syncthreads();

    const bool inBounds = x < imageWidth && y < imageHeight;
    bool isBright = false;
    if (inBounds) {
        const RGB_Color pixel = inputPixels[y * imageWidth + x];
        isBright = pixel.r + pixel.g + pixel.b > 382;
        if (isBright) atomicAdd(total, 1);
    }

    __syncthreads();
    if (!inBounds) return;

    const int blockStartX = static_cast<int>(blockIdx.x * blockDim.x);
    const int blockStartY = static_cast<int>(blockIdx.y * blockDim.y);
    const int blockWidth = min(static_cast<int>(blockDim.x), imageWidth - blockStartX);
    const int blockHeight = min(static_cast<int>(blockDim.y), imageHeight - blockStartY);
    const int blockPixelCount = blockWidth * blockHeight;
    const bool majorityBright = *total > blockPixelCount / 2;
    outputText[y * imageWidth + x] = isBright == majorityBright ? '1' : '0';
}

__global__ void GPU_tileFrame(const char* inputPixels, char* outputText, int width, int height) {
    const int x = blockIdx.x * blockDim.x + threadIdx.x;
    const int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= width || y >= height) return;

    int idx = y * width + x;
    bool self = charToBool(inputPixels[idx]);

    bool topLeft     = getChar(inputPixels, x - 1, y - 1, width, height);
    bool top         = getChar(inputPixels, x,     y - 1, width, height);
    bool topRight    = getChar(inputPixels, x + 1, y - 1, width, height);
    bool left        = getChar(inputPixels, x - 1, y,     width, height);
    bool right       = getChar(inputPixels, x + 1, y,     width, height);
    bool bottomLeft  = getChar(inputPixels, x - 1, y + 1, width, height);
    bool bottom      = getChar(inputPixels, x,     y + 1, width, height);
    bool bottomRight = getChar(inputPixels, x + 1, y + 1, width, height);

    outputText[idx] = tileMiddleCharacter(topLeft, top, topRight, left, self, right, bottomLeft, bottom, bottomRight);
}

//| MARK: MAIN
int main() {
    const string framesFolder = "extracted_frames";
    if (!fs::exists(framesFolder) || !fs::is_directory(framesFolder)) {
        cerr << "Frames folder does not exist: " << framesFolder << "\n";
        return 1;
    }

    // collect PNGs
    vector<fs::path> framePaths;
    for (const auto& entry : fs::directory_iterator(framesFolder))
        if (entry.path().extension() == ".png")
            framePaths.push_back(entry.path());

    // Numeric-aware sort: extract trailing number (if any) and sort by numeric value,
    // otherwise fall back to lexicographic compare.
    auto extract_trailing_number = [](const fs::path &p) -> long long {
        string s = p.stem().string(); // filename without extension
        // find last run of digits
        for (int i = (int)s.size() - 1; i >= 0; --i) {
            if (isdigit((unsigned char)s[i])) {
                int j = i;
                while (j >= 0 && isdigit((unsigned char)s[j])) --j;
                string numstr = s.substr(j + 1, i - j);
                try {
                    return stoll(numstr);
                } catch (...) {
                    return -1;
                }
            }
        }
        return -1;
    };

    sort(framePaths.begin(), framePaths.end(),
        [&extract_trailing_number](const fs::path &a, const fs::path &b) {
            long long na = extract_trailing_number(a);
            long long nb = extract_trailing_number(b);
            if (na >= 0 && nb >= 0) return na < nb;
            if (na >= 0 && nb < 0) return true;   // numbers come before non-numbers
            if (na < 0 && nb >= 0) return false;
            return a.string() < b.string();        // fallback
    });

    if (framePaths.empty()) {
        cerr << "No PNG frames found in folder: " << framesFolder << "\n";
        return 1;
    }

    // --- Load first frame to get width/height ---
    int width, height, channels;
    {
        unsigned char* pixelData = stbi_load(framePaths[0].string().c_str(), &width, &height, &channels, 0);
        if (!pixelData) {
            cerr << "Failed to load first frame.\n";
            return 1;
        }
        stbi_image_free(pixelData);
    }

    // --- Open one output .bin file for all frames ---
    string binFileName = "./frames_combined.bin";
    FILE* file = fopen(binFileName.c_str(), "wb");
    if (!file) {
        cerr << "Failed to open " << binFileName << " for writing.\n";
        return 1;
    }

    // Write width, height, and newline
    fprintf(file, "%d %d %d\n", width, height, framePaths.size());

    int frameCount = 0;
    for (const auto& framePath : framePaths) {
        int w, h, ch;
        unsigned char* pixelData = stbi_load(framePath.string().c_str(), &w, &h, &ch, 0);
        if (!pixelData) {
            cerr << "Failed to load " << framePath << "\n";
            ++frameCount;
            continue;
        }

        // Validate same size as first frame
        if (w != width || h != height) {
            cerr << "Warning: frame " << framePath << " has different dimensions. Skipped.\n";
            stbi_image_free(pixelData);
            ++frameCount;
            continue;
        }

        RGB_Color* inputPixels = new RGB_Color[width * height];
        for (int i = 0; i < width * height; ++i) {
            inputPixels[i].r = pixelData[i * ch + 0];
            inputPixels[i].g = pixelData[i * ch + 1];
            inputPixels[i].b = pixelData[i * ch + 2];
        }
        stbi_image_free(pixelData);

        // --- GPU setup ---
        dim3 threadsPerBlock(32, 16);
        dim3 blocksPerGrid(
            (width + threadsPerBlock.x - 1) / threadsPerBlock.x,
            (height + threadsPerBlock.y - 1) / threadsPerBlock.y
        );
        size_t asciiSize = static_cast<size_t>(width) * height;

        char* d_asciiBuffer = nullptr;
        char* d_tiledBuffer = nullptr;
        RGB_Color* d_inputPixels = nullptr;

        if (cudaMalloc(&d_asciiBuffer, asciiSize) != cudaSuccess ||
            cudaMalloc(&d_tiledBuffer, asciiSize) != cudaSuccess ||
            cudaMalloc(&d_inputPixels, width * height * sizeof(RGB_Color)) != cudaSuccess) {
            cerr << "cudaMalloc failed.\n";
            if (d_asciiBuffer) cudaFree(d_asciiBuffer);
            if (d_tiledBuffer) cudaFree(d_tiledBuffer);
            if (d_inputPixels) cudaFree(d_inputPixels);
            delete[] inputPixels;
            continue;
        }

        size_t sharedSize = sizeof(int);
        cudaMemcpy(d_inputPixels, inputPixels, width * height * sizeof(RGB_Color), cudaMemcpyHostToDevice);
        GPU_processFrame<<<blocksPerGrid, threadsPerBlock, sharedSize>>>(d_inputPixels, d_asciiBuffer, width, height);
        cudaDeviceSynchronize();

        GPU_tileFrame<<<blocksPerGrid, threadsPerBlock>>>(d_asciiBuffer, d_tiledBuffer, width, height);
        cudaDeviceSynchronize();

        vector<char> asciiOutput(width * height);
        cudaMemcpy(asciiOutput.data(), d_tiledBuffer, asciiSize, cudaMemcpyDeviceToHost);

        // --- Write this frame to the combined .bin ---
        fwrite(asciiOutput.data(), sizeof(char), asciiOutput.size(), file);

        // Cleanup
        cudaFree(d_asciiBuffer);
        cudaFree(d_tiledBuffer);
        cudaFree(d_inputPixels);
        delete[] inputPixels;
        if (frameCount % 100 == 0) {
        cout << "Processed frame " << setfill('0') << setw(6) << frameCount 
             << ": " << framePath.filename().string() << "\n";
        }
        ++frameCount;
    }

    fclose(file);
    cout << "All frames written to " << binFileName << "\n";
    return 0;
}


/*
dim3 blocksPerGrid(
    (width + threadsPerBlock.x - 1) / threadsPerBlock.x,
    (height + threadsPerBlock.y - 1) / threadsPerBlock.y
);
        */