// The runtime symbols compiled Roc calls: the allocator (counting live blocks, for the leak
// check), and what Roc says when it stops.
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Atomic: background work allocates on a thread of its own.
static atomic_long live = 0;
long contacts_live_blocks(void) { return live; }

typedef struct { size_t size; size_t pad; } Header;

void *roc_alloc(size_t length, size_t alignment) {
    (void)alignment;
    Header *h = malloc(sizeof(Header) + length);
    if (!h) abort();
    h->size = length;
    live++;
    return h + 1;
}
void roc_dealloc(void *ptr, size_t alignment) {
    (void)alignment;
    if (!ptr) return;
    live--;
    free((Header *)ptr - 1);
}
void *roc_realloc(void *ptr, size_t length, size_t alignment) {
    void *next = roc_alloc(length, alignment);
    if (ptr) {
        size_t old = ((Header *)ptr - 1)->size;
        memcpy(next, ptr, old < length ? old : length);
        roc_dealloc(ptr, alignment);
    }
    return next;
}
void roc_dbg(const unsigned char *bytes, size_t len) { fprintf(stderr, "dbg: %.*s\n", (int)len, bytes); }
void roc_expect_failed(const unsigned char *bytes, size_t len) { fprintf(stderr, "expect failed: %.*s\n", (int)len, bytes); abort(); }
void roc_crashed(const unsigned char *bytes, size_t len) { fprintf(stderr, "Roc crashed: %.*s\n", (int)len, bytes); abort(); }
