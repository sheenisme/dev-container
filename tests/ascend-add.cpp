// Run in a short-lived process on logical card 0, never a host physical index.
#include <acl/acl.h>
#include <aclnnop/aclnn_add.h>
#include <cstdio>
#include <cstdlib>

#define CHECK(call) do { auto rc = (call); if (rc != 0) { \
    std::fprintf(stderr, "%s failed (code %d)\n", #call, int(rc)); \
    return EXIT_FAILURE; } } while (0)

int main() {
    CHECK(aclInit(nullptr));
    uint32_t count = 0;
    CHECK(aclrtGetDeviceCount(&count));
    if (!count) {
        std::fprintf(stderr, "No accessible NPU. Check device allocation and driver access.\n");
        return EXIT_FAILURE;
    }
    CHECK(aclrtSetDevice(0));
    aclrtStream stream = nullptr;
    CHECK(aclrtCreateStream(&stream));
    float a[] = {1, 2, 3, 4}, b[] = {5, 6, 7, 8}, out[4] = {}, one = 1;
    int64_t shape[] = {4}, stride[] = {1};
    void *mem[3] = {}, *workspace = nullptr;
    aclTensor *tensor[3] = {};
    for (int i = 0; i < 3; ++i) {
        CHECK(aclrtMalloc(&mem[i], sizeof(a), ACL_MEM_MALLOC_NORMAL_ONLY));
        tensor[i] = aclCreateTensor(shape, 1, ACL_FLOAT, stride, 0, ACL_FORMAT_ND, shape, 1, mem[i]);
        if (!tensor[i]) return EXIT_FAILURE;
    }
    CHECK(aclrtMemcpy(mem[0], sizeof(a), a, sizeof(a), ACL_MEMCPY_HOST_TO_DEVICE));
    CHECK(aclrtMemcpy(mem[1], sizeof(b), b, sizeof(b), ACL_MEMCPY_HOST_TO_DEVICE));
    aclScalar *alpha = aclCreateScalar(&one, ACL_FLOAT);
    if (!alpha) return EXIT_FAILURE;
    uint64_t bytes = 0;
    aclOpExecutor *executor = nullptr;
    CHECK(aclnnAddGetWorkspaceSize(tensor[0], tensor[1], alpha, tensor[2], &bytes, &executor));
    if (bytes) CHECK(aclrtMalloc(&workspace, bytes, ACL_MEM_MALLOC_NORMAL_ONLY));
    CHECK(aclnnAdd(workspace, bytes, executor, stream));
    CHECK(aclrtSynchronizeStream(stream));
    CHECK(aclrtMemcpy(out, sizeof(out), mem[2], sizeof(out), ACL_MEMCPY_DEVICE_TO_HOST));
    if (workspace) CHECK(aclrtFree(workspace));
    CHECK(aclDestroyScalar(alpha));
    for (int i = 0; i < 3; ++i) {
        CHECK(aclDestroyTensor(tensor[i]));
        CHECK(aclrtFree(mem[i]));
    }
    CHECK(aclrtDestroyStream(stream));
    CHECK(aclrtResetDevice(0));
    CHECK(aclFinalize());
    for (int i = 0; i < 4; ++i) {
        if (out[i] != a[i] + b[i]) {
            std::fprintf(stderr, "Unexpected output at %d: %g\n", i, out[i]);
            return EXIT_FAILURE;
        }
    }
    std::puts("Ascend ACLNN Add passed: 6 8 10 12");
}
