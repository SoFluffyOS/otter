// Copies pictures from shared memory to an Android surface. All but
// otter_pictures_hold run on the isolate of native_textures.dart.
#include <android/native_window_jni.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <unistd.h>

#define EXPORT __attribute__((visibility("default")))

JNIEXPORT jlong JNICALL
Java_dev_sofluffy_otter_1pictures_OtterPicturesPlugin_window(JNIEnv *env, jobject self, jobject surface) {
    (void)self;
    return (jlong)(intptr_t)ANativeWindow_fromSurface(env, surface);
}

EXPORT void otter_pictures_release(intptr_t window) { ANativeWindow_release((ANativeWindow *)window); }

// A descriptor of our own for the same memory, or -1.
EXPORT int otter_pictures_hold(int fd) { return fcntl(fd, F_DUPFD_CLOEXEC, 0); }

EXPORT void otter_pictures_close(int fd) { close(fd); }

// Reads all of it. Mapping the memory would be a little faster, but a program
// that makes it smaller meanwhile would end Otter.
static int read_all(int fd, uint8_t *to, size_t size, int64_t at) {
    while (size > 0) {
        const ssize_t n = pread64(fd, to, size, at);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        to += n, at += n, size -= (size_t)n;
    }
    return 0;
}

// Blue, green, red, alpha to red, green, blue, alpha. The bits of alpha in
// `solid` are set whatever they were.
static void turn(uint32_t *row, int width, uint32_t solid) {
    for (int x = 0; x < width; x++) {
        const uint32_t p = row[x];
        row[x] = solid | (p & 0xff00ff00u) | (p >> 16 & 0xffu) | (p & 0xffu) << 16;
    }
}

// 0 when the picture shows.
EXPORT int otter_pictures_show(intptr_t to, int fd, int64_t offset, int stride, int width, int height, int top,
                               int bottom, int solid) {
    ANativeWindow *window = (ANativeWindow *)to;
    if (width <= 0 || height <= 0 || stride < width * 4 || offset < 0) return -1;
    int failed = ANativeWindow_setBuffersGeometry(window, width, height,
                                                  solid ? WINDOW_FORMAT_RGBX_8888 : WINDOW_FORMAT_RGBA_8888);
    if (failed) return failed;
    // Android keeps the rows outside, or asks for more of them where it has
    // no picture to take them from.
    ARect changed = {0, top, width, bottom};
    ANativeWindow_Buffer buffer;
    failed = ANativeWindow_lock(window, &buffer, &changed);
    if (failed) return failed;
    const int first = changed.top < 0 ? 0 : changed.top;
    int last = changed.bottom < height ? changed.bottom : height;
    if (last > buffer.height) last = buffer.height;
    const int across = width < buffer.width ? width : buffer.width;
    for (int y = first; y < last && !failed; y++) {
        uint8_t *row = (uint8_t *)buffer.bits + (size_t)y * (size_t)buffer.stride * 4;
        failed = read_all(fd, row, (size_t)across * 4, offset + (int64_t)y * stride);
        if (!failed) turn((uint32_t *)row, across, solid ? 0xff000000u : 0);
    }
    const int posted = ANativeWindow_unlockAndPost(window);
    return failed ? failed : posted;
}
