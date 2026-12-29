// The memo fixture's allocator: `roc_alloc` hands back the last freed block of the same size
// and alignment first, so a freed input's address is taken again at once by the next value of
// its size. A slot that kept an input's bytes but not its
// reference would then see a new value at the old address and call it the same. Blocks are never
// returned to the system; the fixture is small. It counts live blocks, for the leak checks.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Each block starts with a header of `prefix` bytes (the alignment, at least 16), whose last word
// is the block's size; Roc's pointer starts after it.
typedef struct Free {
    struct Free *next;
} Free;

typedef struct {
    size_t size;
    size_t prefix;
    Free *last;
} Bucket;

enum { buckets = 512 };
static Bucket freed[buckets];
static size_t used = 0;
static long live = 0;

static size_t prefix_of(size_t alignment) { return alignment > 16 ? alignment : 16; }

static Bucket *bucket(size_t size, size_t prefix) {
    for (size_t i = 0; i < used; i++) {
        if (freed[i].size == size && freed[i].prefix == prefix) return &freed[i];
    }
    if (used == buckets) abort();
    freed[used] = (Bucket){size, prefix, NULL};
    return &freed[used++];
}

static size_t *size_word(void *ptr) { return (size_t *)ptr - 1; }

void *roc_alloc(size_t length, size_t alignment) {
    size_t size = length < sizeof(Free) ? sizeof(Free) : length;
    size_t prefix = prefix_of(alignment);
    Bucket *b = bucket(size, prefix);
    void *ptr;
    if (b->last) {
        ptr = b->last;
        b->last = b->last->next;
    } else {
        void *block = NULL;
        if (posix_memalign(&block, prefix, prefix + size) != 0) abort();
        ptr = (char *)block + prefix;
    }
    *size_word(ptr) = size;
    live++;
    return ptr;
}

void roc_dealloc(void *ptr, size_t alignment) {
    if (!ptr) return;
    Bucket *b = bucket(*size_word(ptr), prefix_of(alignment));
    Free *f = ptr;
    f->next = b->last;
    b->last = f;
    live--;
}

void *roc_realloc(void *ptr, size_t new_length, size_t alignment) {
    void *next = roc_alloc(new_length, alignment);
    if (ptr) {
        size_t old = *size_word(ptr);
        memcpy(next, ptr, old < new_length ? old : new_length);
        roc_dealloc(ptr, alignment);
    }
    return next;
}

/// How many blocks Roc holds now.
long test_alloc_live(void) { return live; }
