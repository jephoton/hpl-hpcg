#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>

#include <cuda_fp16.h>
#include <cuda_runtime.h>
#include <cublas_v2.h>

#define CHECK_CUDA(call)                                                      \
  do {                                                                        \
    cudaError_t err = (call);                                                 \
    if (err != cudaSuccess) {                                                 \
      fprintf(stderr, "CUDA error %s:%d: %s\n", __FILE__, __LINE__,           \
              cudaGetErrorString(err));                                       \
      return 1;                                                               \
    }                                                                         \
  } while (0)

#define CHECK_CUBLAS(call)                                                    \
  do {                                                                        \
    cublasStatus_t st = (call);                                               \
    if (st != CUBLAS_STATUS_SUCCESS) {                                        \
      fprintf(stderr, "cuBLAS error %s:%d: %d\n", __FILE__, __LINE__,         \
              static_cast<int>(st));                                          \
      return 1;                                                               \
    }                                                                         \
  } while (0)

__global__ void stream_triad_kernel(double* __restrict__ c,
                                    const double* __restrict__ a,
                                    const double* __restrict__ b,
                                    double scalar, size_t n) {
  size_t idx = static_cast<size_t>(blockIdx.x) * blockDim.x + threadIdx.x;
  size_t stride = static_cast<size_t>(gridDim.x) * blockDim.x;
  for (size_t i = idx; i < n; i += stride) {
    c[i] = a[i] + scalar * b[i];
  }
}

__global__ void init_double(double* x, double val, size_t n) {
  size_t idx = static_cast<size_t>(blockIdx.x) * blockDim.x + threadIdx.x;
  size_t stride = static_cast<size_t>(gridDim.x) * blockDim.x;
  for (size_t i = idx; i < n; i += stride) x[i] = val;
}

__global__ void init_float(float* x, float val, size_t n) {
  size_t idx = static_cast<size_t>(blockIdx.x) * blockDim.x + threadIdx.x;
  size_t stride = static_cast<size_t>(gridDim.x) * blockDim.x;
  for (size_t i = idx; i < n; i += stride) x[i] = val;
}

__global__ void init_half(__half* x, float val, size_t n) {
  size_t idx = static_cast<size_t>(blockIdx.x) * blockDim.x + threadIdx.x;
  size_t stride = static_cast<size_t>(gridDim.x) * blockDim.x;
  __half hv = __float2half(val);
  for (size_t i = idx; i < n; i += stride) x[i] = hv;
}

static float elapsed_ms(cudaEvent_t start, cudaEvent_t stop) {
  float ms = 0.0f;
  cudaEventElapsedTime(&ms, start, stop);
  return ms;
}

int main() {
  cublasHandle_t handle;
  CHECK_CUBLAS(cublasCreate(&handle));

  cudaEvent_t start, stop;
  CHECK_CUDA(cudaEventCreate(&start));
  CHECK_CUDA(cudaEventCreate(&stop));

  bool all_valid = true;
  double vram_bw_gb_s = 0.0;
  double fp64_gflops = 0.0;
  double fp32_gflops = 0.0;
  double fp16_gflops = 0.0;

  // 1. VRAM Bandwidth (STREAM Triad: 3 x 256 MB = 768 MB)
  {
    const size_t n = 33554432ULL;
    double *da = nullptr, *db = nullptr, *dc = nullptr;
    CHECK_CUDA(cudaMalloc(&da, n * sizeof(double)));
    CHECK_CUDA(cudaMalloc(&db, n * sizeof(double)));
    CHECK_CUDA(cudaMalloc(&dc, n * sizeof(double)));

    init_double<<<256, 256>>>(da, 1.0, n);
    init_double<<<256, 256>>>(db, 2.0, n);
    init_double<<<256, 256>>>(dc, 0.0, n);
    CHECK_CUDA(cudaDeviceSynchronize());

    // Warmup
    for (int i = 0; i < 5; ++i) stream_triad_kernel<<<512, 256>>>(dc, da, db, 3.0, n);
    CHECK_CUDA(cudaDeviceSynchronize());

    const int iters = 150;
    CHECK_CUDA(cudaEventRecord(start));
    for (int i = 0; i < iters; ++i) stream_triad_kernel<<<512, 256>>>(dc, da, db, 3.0, n);
    CHECK_CUDA(cudaEventRecord(stop));
    CHECK_CUDA(cudaEventSynchronize(stop));

    double sec = elapsed_ms(start, stop) / 1e3;
    vram_bw_gb_s = (static_cast<double>(iters) * 3.0 * n * sizeof(double)) / sec / 1e9;

    double check = 0.0;
    CHECK_CUDA(cudaMemcpy(&check, dc, sizeof(double), cudaMemcpyDeviceToHost));
    if (std::fabs(check - 7.0) > 1e-9) all_valid = false;

    cudaFree(da);
    cudaFree(db);
    cudaFree(dc);
  }

  // 2. FP64 GEMM (HPL-style dense double precision)
  {
    const int n = 4096;
    const size_t elems = static_cast<size_t>(n) * n;
    double *da = nullptr, *db = nullptr, *dc = nullptr;
    CHECK_CUDA(cudaMalloc(&da, elems * sizeof(double)));
    CHECK_CUDA(cudaMalloc(&db, elems * sizeof(double)));
    CHECK_CUDA(cudaMalloc(&dc, elems * sizeof(double)));

    init_double<<<256, 256>>>(da, 1.0, elems);
    init_double<<<256, 256>>>(db, 0.5, elems);
    init_double<<<256, 256>>>(dc, 0.0, elems);
    CHECK_CUDA(cudaDeviceSynchronize());

    const double alpha = 1.0, beta = 0.0;
    CHECK_CUBLAS(cublasDgemm(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                             &alpha, da, n, db, n, &beta, dc, n));
    CHECK_CUDA(cudaDeviceSynchronize());

    const int iters = 15;
    CHECK_CUDA(cudaEventRecord(start));
    for (int i = 0; i < iters; ++i) {
      CHECK_CUBLAS(cublasDgemm(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                               &alpha, da, n, db, n, &beta, dc, n));
    }
    CHECK_CUDA(cudaEventRecord(stop));
    CHECK_CUDA(cudaEventSynchronize(stop));

    double sec = elapsed_ms(start, stop) / 1e3;
    double flops = static_cast<double>(iters) * 2.0 * n * n * n;
    fp64_gflops = flops / sec / 1e9;

    double check = 0.0;
    CHECK_CUDA(cudaMemcpy(&check, dc, sizeof(double), cudaMemcpyDeviceToHost));
    if (std::fabs(check - (0.5 * n)) > 1e-4) all_valid = false;

    cudaFree(da);
    cudaFree(db);
    cudaFree(dc);
  }

  // 3. FP32 GEMM (Single precision)
  {
    const int n = 8192;
    const size_t elems = static_cast<size_t>(n) * n;
    float *da = nullptr, *db = nullptr, *dc = nullptr;
    CHECK_CUDA(cudaMalloc(&da, elems * sizeof(float)));
    CHECK_CUDA(cudaMalloc(&db, elems * sizeof(float)));
    CHECK_CUDA(cudaMalloc(&dc, elems * sizeof(float)));

    init_float<<<256, 256>>>(da, 1.0f, elems);
    init_float<<<256, 256>>>(db, 0.5f, elems);
    init_float<<<256, 256>>>(dc, 0.0f, elems);
    CHECK_CUDA(cudaDeviceSynchronize());

    const float alpha = 1.0f, beta = 0.0f;
    CHECK_CUBLAS(cublasSgemm(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                             &alpha, da, n, db, n, &beta, dc, n));
    CHECK_CUDA(cudaDeviceSynchronize());

    const int iters = 40;
    CHECK_CUDA(cudaEventRecord(start));
    for (int i = 0; i < iters; ++i) {
      CHECK_CUBLAS(cublasSgemm(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                               &alpha, da, n, db, n, &beta, dc, n));
    }
    CHECK_CUDA(cudaEventRecord(stop));
    CHECK_CUDA(cudaEventSynchronize(stop));

    double sec = elapsed_ms(start, stop) / 1e3;
    double flops = static_cast<double>(iters) * 2.0 * n * n * n;
    fp32_gflops = flops / sec / 1e9;

    float check = 0.0f;
    CHECK_CUDA(cudaMemcpy(&check, dc, sizeof(float), cudaMemcpyDeviceToHost));
    if (std::fabs(check - (0.5f * n)) > 1.0f) all_valid = false;

    cudaFree(da);
    cudaFree(db);
    cudaFree(dc);
  }

  // 4. FP16 Tensor Core GEMM (HPL-MxP / AI workload)
  {
    const int n = 8192;
    const size_t elems = static_cast<size_t>(n) * n;
    __half *da = nullptr, *db = nullptr;
    float *dc = nullptr;
    CHECK_CUDA(cudaMalloc(&da, elems * sizeof(__half)));
    CHECK_CUDA(cudaMalloc(&db, elems * sizeof(__half)));
    CHECK_CUDA(cudaMalloc(&dc, elems * sizeof(float)));

    init_half<<<256, 256>>>(da, 1.0f, elems);
    init_half<<<256, 256>>>(db, 0.5f, elems);
    init_float<<<256, 256>>>(dc, 0.0f, elems);
    CHECK_CUDA(cudaDeviceSynchronize());

    const float alpha = 1.0f, beta = 0.0f;
    CHECK_CUBLAS(cublasGemmEx(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                              &alpha, da, CUDA_R_16F, n, db, CUDA_R_16F, n,
                              &beta, dc, CUDA_R_32F, n, CUBLAS_COMPUTE_32F,
                              CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    CHECK_CUDA(cudaDeviceSynchronize());

    const int iters = 120;
    CHECK_CUDA(cudaEventRecord(start));
    for (int i = 0; i < iters; ++i) {
      CHECK_CUBLAS(cublasGemmEx(handle, CUBLAS_OP_N, CUBLAS_OP_N, n, n, n,
                                &alpha, da, CUDA_R_16F, n, db, CUDA_R_16F, n,
                                &beta, dc, CUDA_R_32F, n, CUBLAS_COMPUTE_32F,
                                CUBLAS_GEMM_DEFAULT_TENSOR_OP));
    }
    CHECK_CUDA(cudaEventRecord(stop));
    CHECK_CUDA(cudaEventSynchronize(stop));

    double sec = elapsed_ms(start, stop) / 1e3;
    double flops = static_cast<double>(iters) * 2.0 * n * n * n;
    fp16_gflops = flops / sec / 1e9;

    float check = 0.0f;
    CHECK_CUDA(cudaMemcpy(&check, dc, sizeof(float), cudaMemcpyDeviceToHost));
    if (std::fabs(check - (0.5f * n)) > 2.0f) all_valid = false;

    cudaFree(da);
    cudaFree(db);
    cudaFree(dc);
  }

  printf(
      "{\"valid\": %s, \"vram_bw_gb_s\": %.2f, \"fp64_gflops\": %.2f, "
      "\"fp32_gflops\": %.2f, \"fp16_gflops\": %.2f}\n",
      all_valid ? "true" : "false", vram_bw_gb_s, fp64_gflops, fp32_gflops,
      fp16_gflops);

  cudaEventDestroy(start);
  cudaEventDestroy(stop);
  cublasDestroy(handle);
  return all_valid ? 0 : 1;
}
