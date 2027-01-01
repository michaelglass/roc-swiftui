// The runtime symbols compiled Roc calls: the allocator (counting live blocks, for the leak
// check), and what Roc says when it stops.
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <malloc/malloc.h>

#include "../../../../packages/view/host/Cleared.h"

// Atomic: background work allocates on a thread of its own.
static atomic_long live = 0;
long contacts_live_blocks(void) { return live; }

// Small allocations cleared, as packages/view/runtime/Runtime.c clears them.
void *roc_alloc(size_t length, size_t alignment) {
    (void)alignment;
    void *ptr = malloc(length ? length : 1);
    if (!ptr) abort();
    size_t size = malloc_size(ptr);
    if (size <= ROC_CLEARED) memset(ptr, 0, size);
    live++;
    return ptr;
}
void roc_dealloc(void *ptr, size_t alignment) {
    (void)alignment;
    if (!ptr) return;
    live--;
    free(ptr);
}
void *roc_realloc(void *ptr, size_t length, size_t alignment) {
    if (!ptr) return roc_alloc(length, alignment);
    void *next = realloc(ptr, length ? length : 1);
    if (!next) abort();
    return next;
}
void roc_dbg(const unsigned char *bytes, size_t len) { fprintf(stderr, "dbg: %.*s\n", (int)len, bytes); }
void roc_expect_failed(const unsigned char *bytes, size_t len) { fprintf(stderr, "expect failed: %.*s\n", (int)len, bytes); abort(); }
void roc_crashed(const unsigned char *bytes, size_t len) { fprintf(stderr, "Roc crashed: %.*s\n", (int)len, bytes); abort(); }
