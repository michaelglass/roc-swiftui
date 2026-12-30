// The runtime symbols compiled Roc calls, which every host defines: memory from the system
// allocator, and what Roc says when it prints (`dbg`), fails an `expect` or stops. It includes the
// app's generated glue header (on the include path), so each definition is checked against the
// declaration Roc calls. Compile it with clang beside the app's archive.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <malloc/malloc.h>

// The generated header defines a `static` guarded wrapper for every provided function, for
// Swift; a C file that calls none of them would warn of each (a boundary: generated code).
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "roc_swift_abi.h"
#pragma clang diagnostic pop

/// The largest alignment `malloc` gives on Apple platforms; Roc asks for no more.
#define ROC_MAX_ALIGN 16

static void aligned_or_stop(size_t alignment) {
    if (alignment > ROC_MAX_ALIGN) {
        fprintf(stderr, "Roc asked for memory aligned to %zu bytes, more than malloc gives\n", alignment);
        abort();
    }
}

/// At least one byte: `malloc(0)` and `realloc(p, 0)` may answer NULL, which Roc never takes.
static size_t at_least_one(size_t length) { return length == 0 ? 1 : length; }

/// The allocations cleared: large enough for a function and what it was given, whose memory is compared
/// (packages/view/host/LazyParts.swift).
#define CLEARED 512

/// `length` bytes for Roc, aligned as it asks; stops when there is no memory. A small allocation is all zeros,
/// so that two given the same things are the same bytes, those between and after them too.
void *_Nonnull roc_alloc(size_t length, size_t alignment) {
    aligned_or_stop(alignment);
    void *ptr = malloc(at_least_one(length));
    if (!ptr) abort();
    size_t size = malloc_size(ptr);
    if (size <= CLEARED) memset(ptr, 0, size);
    return ptr;
}

/// Gives back memory `roc_alloc` or `roc_realloc` gave.
void roc_dealloc(void *_Nullable ptr, size_t alignment) {
    (void)alignment;
    free(ptr);
}

/// `ptr`'s memory grown or shrunk to `new_length` bytes, its contents kept.
void *_Nonnull roc_realloc(void *_Nullable ptr, size_t new_length, size_t alignment) {
    aligned_or_stop(alignment);
    void *next = realloc(ptr, at_least_one(new_length));
    if (!next) abort();
    return next;
}

/// Writes `label`, then Roc's `len` bytes as they are (a NUL among them too), then a newline.
static void say(const char *label, const uint8_t *_Nullable bytes, size_t len) {
    fputs(label, stderr);
    if (bytes && len > 0) fwrite(bytes, 1, len, stderr);
    fputc('\n', stderr);
}

/// What a `dbg` prints, on standard error.
void roc_dbg(const uint8_t *_Nullable bytes, size_t len) { say("dbg: ", bytes, len); }

/// An `expect` that failed while the app ran: reported, and the app goes on, as upstream's
/// runtimes do.
void roc_expect_failed(const uint8_t *_Nullable bytes, size_t len) { say("expect failed: ", bytes, len); }

/// Roc stopped (a `crash`, or a broken contract): says why, and stops.
void roc_crashed(const uint8_t *_Nullable bytes, size_t len) {
    say("Roc crashed: ", bytes, len);
    abort();
}
