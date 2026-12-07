extern "C" {
    __declspec(dllexport) unsigned long NvOptimusEnablement = 0x00000001;
}
#include "cuda_runtime.h"
#include "opencv2/opencv.hpp"


#include <filesystem>
#include <iostream>
#include <vector>
#include <iomanip>
#include <chrono>
#include <string>
#include <cmath>

using namespace std;
namespace fs = filesystem;
using namespace chrono;

struct RGB_Color {
    unsigned char r, g, b, a; 
};

// MARK: Kernel
// ---------- GPU kernel (nearest neighbor) ----------
// Don't modify this, it works somehow and I don't know why
__global__ void GPU_scaleImageKernel(const RGB_Color* input, RGB_Color* output,
                                     int inputWidth, int inputHeight, int outputWidth, int outputHeight,
                                     float scaleX, float scaleY) {
    const int x = blockIdx.x * blockDim.x + threadIdx.x;
    const int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= outputWidth || y >= outputHeight) return;

    float srcX = (x + 0.5f) / scaleX - 0.5f;
    float srcY = (y + 0.5f) / scaleY - 0.5f;

    int inX = (int)roundf(srcX);
    int inY = (int)roundf(srcY);

    if (inX < 0) inX = 0;
    if (inX >= inputWidth) inX = inputWidth - 1;
    if (inY < 0) inY = 0;
    if (inY >= inputHeight) inY = inputHeight - 1;

    output[y * outputWidth + x] = input[inY * inputWidth + inX];
}

// MARK: writeImage
bool writeImage(const RGB_Color* colors, int width, int height, const std::string &filename) {
    if (!colors) {
        std::cerr << "Error: colors pointer is null\n";
        return false;
    }

    // Create a cv::Mat with 3 channels (CV_8UC3)
    cv::Mat img(height, width, CV_8UC3);

    // Copy RGB_Color array into cv::Mat
    for (int y = 0; y < height; ++y) {
        cv::Vec3b* row = img.ptr<cv::Vec3b>(y);
        for (int x = 0; x < width; ++x) {
            const RGB_Color& c = colors[y * width + x];
            row[x] = cv::Vec3b(c.b, c.g, c.r); // OpenCV uses BGR by default, but imwrite works fine
        }
    }

    // Write the image
    return cv::imwrite("extracted_frames/" + filename, img);
}

// MARK: scaleImage
int makeScaledImage(vector<RGB_Color> &colors, int width, int height, float scaleX, float scaleY, const string &fileName, RGB_Color* d_inputArray, RGB_Color* d_outputArray) {
    // Example: print first pixel RGB values
    const int scaledWidth = ceil(width * scaleX);
    const int scaledHeight = ceil(height * scaleY);

    cudaError_t status;
    //| Create input array
    size_t inputArraySize = width * height * sizeof(RGB_Color);

    //| Copy input array
    status = cudaMemcpy(d_inputArray, colors.data(), inputArraySize, cudaMemcpyHostToDevice);
    if (status != cudaSuccess) {
        cerr << "[CUDA ERROR - COPY]  input array memcpy failed\n";
        return 1;
    }

    //| Create output array
    size_t outputArraySize = scaledWidth * scaledHeight * sizeof(RGB_Color);

    //| Launch Kernel
    dim3 threadsPerBlock(32, 16);
    dim3 blocksPerGrid((scaledWidth + threadsPerBlock.x - 1) / threadsPerBlock.x,
                       (scaledHeight + threadsPerBlock.y - 1) / threadsPerBlock.y);
    if (blocksPerGrid.x == 0 || blocksPerGrid.y == 0) {
        cerr << "BLOCKS PER GRID IS 0\n";
    }
    GPU_scaleImageKernel<<<blocksPerGrid, threadsPerBlock>>>(d_inputArray, d_outputArray, width, height,
                                                             scaledWidth, scaledHeight, scaleX, scaleY);
    status = cudaGetLastError();
    //| Check kernel launch
    if (status != cudaSuccess) {
        cerr << "[KERNEL ERROR - LAUNCH]  " << cudaGetErrorString(status) << "\n";
        return 1;
    }
    status = cudaDeviceSynchronize();
    if (status != cudaSuccess) {
        cerr << "[CUDA ERROR - SYNC]  " << cudaGetErrorString(status) << "\n";
        return 1;
    }

    RGB_Color* scaledImage = (RGB_Color*)malloc(outputArraySize);
    if (scaledImage == nullptr) {
        cerr << "[HOST ERROR - MALLOC]  scaledImage alloc failed\n";
        return 1;
    }

    //| Copy kernel output
    status = cudaMemcpy(scaledImage, d_outputArray, outputArraySize, cudaMemcpyDeviceToHost);
    if (status != cudaSuccess) {
        cerr << "[CUDA ERROR - COPY]  device output to host copy failed\n";
        free(scaledImage);
        return 1;
    }

    if (!writeImage(scaledImage, scaledWidth, scaledHeight, fileName)) {
        cerr << "[IMAGE ERROR - WRITE]  writeImage failed\n";
        free(scaledImage);
        return 1;
    }
    free(scaledImage);
    return 0;
}


// MARK: Main
int main(int argc, char** argv) {
    if (argc != 1 && argc != 2 && argc != 4) {
        cerr << "Usage: " << argv[0] << " [video-path [scaleX scaleY]]\n";
        return 1;
    }

    const string path = argc >= 2 ? argv[1] : "src/assets/rickroll.mp4";
    const float scaleX = argc == 4 ? stof(argv[2]) : 0.05f;
    const float scaleY = argc == 4 ? stof(argv[3]) : 0.05f;

    cudaFree(0);
    ios::sync_with_stdio(false);

    cout << "Scaling frames with scaleX=" << scaleX << ", scaleY=" << scaleY << "\n";

    // --- same CUDA device setup as before ---
    int deviceCount = 0;
    cudaError_t status = cudaGetDeviceCount(&deviceCount);
    if (status != cudaSuccess || deviceCount == 0) {
        cerr << "No CUDA devices found\n";
        return 1;
    }
    status = cudaSetDevice(0);
    if (status != cudaSuccess) {
        cerr << "cudaSetDevice failed: " << cudaGetErrorString(status) << "\n";
        return 1;
    }

    cv::VideoCapture cap(path);
    if (!cap.isOpened()) {
        cerr << "Cannot open video file: " << path << "\n";
        return 1;
    }

    cv::Mat frame, rgbFrame;
    int idx = 0;
    vector<RGB_Color> colors;
    // After cv::VideoCapture cap(path);
    cap.read(frame);
    if (frame.empty()) {
        cerr << "First frame failed to read.\n";
        return 1;
    }
    cv::cvtColor(frame, rgbFrame, cv::COLOR_BGR2RGB);
    int width = rgbFrame.cols;
    int height = rgbFrame.rows;
    const int scaledWidth = ceil(width * scaleX);
    const int scaledHeight = ceil(height * scaleY);

    RGB_Color* d_inputArray = nullptr;
    RGB_Color* d_outputArray = nullptr;
    size_t inputArraySize = 0;
    size_t outputArraySize = 0;

    // Preallocate GPU buffers
    inputArraySize = width * height * sizeof(RGB_Color);
    outputArraySize = scaledWidth * scaledHeight * sizeof(RGB_Color);

    status = cudaMalloc((void**)&d_inputArray, inputArraySize);
    if (status != cudaSuccess) {
        cerr << "[CUDA ERROR - ALLOC] Failed to allocate input array\n";
        return 1;
    }
    status = cudaMalloc((void**)&d_outputArray, outputArraySize);
    if (status != cudaSuccess) {
        cerr << "[CUDA ERROR - ALLOC] Failed to allocate output array\n";
        cudaFree(d_inputArray);
        return 1;
    }

    while (cap.read(frame)) {
        if (frame.empty()) {
            cerr << "Empty frame at index " << idx << ", skipping\n";
            idx++;
            continue;
        }

        cv::cvtColor(frame, rgbFrame, cv::COLOR_BGR2RGB);
        int width  = rgbFrame.cols;
        int height = rgbFrame.rows;

        if (colors.size() != width * height) colors.resize(width * height);

        for (int y = 0; y < height; ++y) {
            const cv::Vec3b* row = rgbFrame.ptr<cv::Vec3b>(y);
            for (int x = 0; x < width; ++x) {
                colors[y * width + x] = { row[x][2], row[x][1], row[x][0], 0 };
            }
        }

        string name = "downscaled_frame_" + to_string(idx) + ".png";

        // <-- pass scaleX and scaleY from command line -->
        if (makeScaledImage(colors, width, height, scaleX, scaleY, name, d_inputArray, d_outputArray)) {
            idx++;
            continue;
        }
        idx++;
        if (idx % 100 == 0) {
            cout << "Processed Frame: " << idx << "\n";
        }
    }
    cudaFree(d_inputArray);
    cudaFree(d_outputArray);

    return 0;
}