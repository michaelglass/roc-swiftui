// See ViewDiff.h. It reads the glue's types, with a keyed middle and the events a node hears
// compared by name.
#include "ViewDiff.h"

#include <assert.h>
#include <pthread.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

// The tags of `View`, numbered as Roc numbers them (by name). A host's tests that hold
// the C diff's bytes against `View.diff`'s fail if these move.
enum { NODE_ELEMENT = 0, NODE_LAZY = 1, NODE_TEXT = 2 };
enum { OP_MOUNT = 1, OP_INSERT = 2, OP_REMOVE = 3, OP_REPLACE = 4, OP_SET_ATTR = 5, OP_REMOVE_ATTR = 6, OP_SET_TEXT = 7, OP_SET_LISTENS = 8, OP_ORDER = 9 };

typedef struct {
    uint8_t *out;
    size_t n, cap;
    int full;
    uint16_t path[255];
    uint8_t depth;
    ViewDiffCounts *counts;
} Writer;

// A string's bytes and length: a small one is held in the struct, its length in the last byte.
static const uint8_t *str_bytes(const RocStr *s) { return (intptr_t)s->length < 0 ? (const uint8_t *)s : s->bytes; }
static size_t str_len(const RocStr *s) {
    return (intptr_t)s->length < 0 ? (((const uint8_t *)s)[sizeof(RocStr) - 1] & 0x7f) : s->length;
}
static int same_str(const RocStr *a, const RocStr *b) {
    if (a->bytes == b->bytes && a->length == b->length && a->capacity_or_alloc_ptr == b->capacity_or_alloc_ptr) return 1;
    size_t n = str_len(a);
    return n == str_len(b) && memcmp(str_bytes(a), str_bytes(b), n) == 0;
}
static int same_list(const RocList *a, const RocList *b) { return a->elements == b->elements && a->length == b->length; }

static void raw(Writer *w, const void *p, size_t n) {
    if (w->full || w->n + n > w->cap) { w->full = 1; return; }
    memcpy(w->out + w->n, p, n);
    w->n += n;
}
static void u8(Writer *w, uint8_t v) { raw(w, &v, 1); }
static void u32(Writer *w, uint32_t v) {
    uint8_t b[4] = {(uint8_t)v, (uint8_t)(v >> 8), (uint8_t)(v >> 16), (uint8_t)(v >> 24)};
    raw(w, b, 4);
}
static void u16(Writer *w, uint16_t v) {
    uint8_t b[2] = {(uint8_t)v, (uint8_t)(v >> 8)};
    raw(w, b, 2);
}
static void str(Writer *w, const RocStr *s) {
    size_t n = str_len(s);
    u32(w, (uint32_t)n);
    raw(w, str_bytes(s), n);
}
// An op's head: its kind and the path, with `last` appended when it is not -1.
static void op(Writer *w, uint8_t kind, long last) {
    u8(w, kind);
    u8(w, (uint8_t)(w->depth + (last >= 0)));
    for (uint8_t i = 0; i < w->depth; i++) u16(w, w->path[i]);
    if (last >= 0) u16(w, (uint16_t)last);
}

static const Roc_RocView *kids_of(const Roc_RocView_Element *e) { return (const Roc_RocView *)e->kids.elements; }

// `node` and everything in it, root first.
static void subtree(Writer *w, const Roc_RocView *node) {
    // Only Roc can draw a lazy part: a platform that hands its views to this diff draws them all first.
    if (node->discriminant == NODE_LAZY) {
        fputs("a lazy part of a view reached the C diff: hand it View.whole(view)\n", stderr);
        abort();
    }
    if (node->discriminant == NODE_TEXT) {
        u8(w, 1);
        str(w, &node->payload.Text);
        return;
    }
    const Roc_RocView_Element *e = &node->payload.Element;
    u8(w, 0);
    str(w, &e->tag);
    str(w, &e->key);
    const Roc_RocView_Element_Attrs *a = (const Roc_RocView_Element_Attrs *)e->attrs.elements;
    u32(w, (uint32_t)e->attrs.length);
    for (size_t i = 0; i < e->attrs.length; i++) {
        str(w, &a[i]._0);
        str(w, &a[i]._1);
    }
    const Roc_RocView_Listen *l = (const Roc_RocView_Listen *)e->on.elements;
    u32(w, (uint32_t)e->on.length);
    for (size_t i = 0; i < e->on.length; i++) str(w, &l[i].event);
    u32(w, (uint32_t)e->kids.length);
    for (size_t i = 0; i < e->kids.length; i++) subtree(w, kids_of(e) + i);
}

// Whether two nodes are the same node in their lists: both texts, or elements of one tag and key.
static int same_kind(const Roc_RocView *a, const Roc_RocView *b) {
    if (a->discriminant != b->discriminant) return 0;
    if (a->discriminant == NODE_TEXT) return 1;
    return same_str(&a->payload.Element.tag, &b->payload.Element.tag) && same_str(&a->payload.Element.key, &b->payload.Element.key);
}

static const Roc_RocView_Element_Attrs *named(const RocList *in, const RocStr *name) {
    const Roc_RocView_Element_Attrs *a = (const Roc_RocView_Element_Attrs *)in->elements;
    for (size_t i = 0; i < in->length; i++)
        if (same_str(&a[i]._0, name)) return a + i;
    return NULL;
}

static void set_attr(Writer *w, const Roc_RocView_Element_Attrs *a) {
    w->counts->attrs++;
    op(w, OP_SET_ATTR, -1);
    str(w, &a->_0);
    str(w, &a->_1);
}

static void compare_attrs(Writer *w, const RocList *x, const RocList *y) {
    if (same_list(x, y)) { w->counts->same_lists++; return; }
    const Roc_RocView_Element_Attrs *a = (const Roc_RocView_Element_Attrs *)x->elements;
    const Roc_RocView_Element_Attrs *b = (const Roc_RocView_Element_Attrs *)y->elements;
    int lined_up = x->length == y->length;
    for (size_t i = 0; lined_up && i < y->length; i++) lined_up = same_str(&a[i]._0, &b[i]._0);
    for (size_t i = 0; i < y->length; i++) {
        const Roc_RocView_Element_Attrs *was = lined_up ? a + i : named(x, &b[i]._0);
        if (!was || !same_str(&was->_1, &b[i]._1)) set_attr(w, b + i);
    }
    if (!lined_up)
        for (size_t i = 0; i < x->length; i++)
            if (!named(y, &a[i]._0)) {
                w->counts->attrs++;
                op(w, OP_REMOVE_ATTR, -1);
                str(w, &a[i]._0);
            }
}

static void compare_listens(Writer *w, const RocList *x, const RocList *y) {
    if (same_list(x, y)) { w->counts->same_lists++; return; }
    const Roc_RocView_Listen *a = (const Roc_RocView_Listen *)x->elements, *b = (const Roc_RocView_Listen *)y->elements;
    int same = x->length == y->length;
    for (size_t i = 0; same && i < y->length; i++) same = same_str(&a[i].event, &b[i].event);
    if (same) return;
    w->counts->listens++;
    op(w, OP_SET_LISTENS, -1);
    u32(w, (uint32_t)y->length);
    for (size_t i = 0; i < y->length; i++) str(w, &b[i].event);
}

static void compare(Writer *w, const Roc_RocView *a, const Roc_RocView *b);

// Compares `a` with `b`, the child at `index` of the node at the writer's path.
static void compare_at(Writer *w, size_t index, const Roc_RocView *a, const Roc_RocView *b) {
    w->path[w->depth++] = (uint16_t)index;
    compare(w, a, b);
    w->depth--;
}
static void insert_at(Writer *w, size_t index, const Roc_RocView *b) {
    w->counts->inserted++;
    op(w, OP_INSERT, (long)index);
    subtree(w, b);
}
static void remove_at(Writer *w, size_t index) {
    w->counts->removed++;
    op(w, OP_REMOVE, (long)index);
}
static void replace_at(Writer *w, size_t index, const Roc_RocView *b) {
    w->counts->replaced++;
    op(w, OP_REPLACE, (long)index);
    subtree(w, b);
}

// A list's nodes by tag and key, so that finding one takes the same time however long the list.
typedef struct {
    const Roc_RocView *nodes;
    uint32_t *slots;  // A node's index plus one, or 0 where there is none.
    size_t mask;
} Places;

static uint64_t hash_str(uint64_t h, const RocStr *s) {
    const uint8_t *b = str_bytes(s);
    for (size_t i = 0, n = str_len(s); i < n; i++) h = (h ^ b[i]) * 0x100000001b3ull;
    return (h ^ 0xff) * 0x100000001b3ull;
}
// The slot that holds the node like `like`, or the empty one where it would go.
static uint32_t *slot_of(const Places *in, const Roc_RocView *like) {
    uint64_t h = 0xcbf29ce484222325ull;
    if (like->discriminant != NODE_TEXT) h = hash_str(hash_str(h, &like->payload.Element.tag), &like->payload.Element.key);
    size_t at = (size_t)(h ^ (h >> 32)) & in->mask;
    while (in->slots[at] && !same_kind(in->nodes + in->slots[at] - 1, like)) at = (at + 1) & in->mask;
    return in->slots + at;
}
static long index_like(const Places *in, const Roc_RocView *like) { return (long)*slot_of(in, like) - 1; }

static void *zeroed(size_t n, size_t size) {
    void *made = calloc(n ? n : 1, size);
    if (!made) abort();
    return made;
}

// Fills `in` with `xs` (its slots to be freed): whether they are all different nodes (no tag and
// key twice, no two texts).
static int distinct(Places *in, const Roc_RocView *xs, size_t n) {
    size_t slots = 4;
    while (slots < 2 * n) slots *= 2;
    *in = (Places){.nodes = xs, .slots = zeroed(slots, sizeof(uint32_t)), .mask = slots - 1};
    for (size_t i = 0; i < n; i++) {
        uint32_t *slot = slot_of(in, xs + i);
        if (*slot) {
            // A key given twice is a mistake in the view: fail a debug build. (Untagged
            // siblings repeat their identity legitimately, and are matched by position.)
            assert(xs[i].discriminant == NODE_TEXT || str_len(&xs[i].payload.Element.key) == 0);
            return 0;
        }
        *slot = (uint32_t)i + 1;
    }
    return 1;
}

// Keyed: the nodes gone are removed, those that stay are put in their new order, then each new
// one is inserted and each that stayed is compared, first to last.
static void keyed(Writer *w, size_t p, const Places *olds, size_t n, const Places *news, size_t m) {
    const Roc_RocView *a = olds->nodes, *b = news->nodes;
    // Where each node that stays is, once the others are gone.
    uint16_t *left = zeroed(n, sizeof *left), *order = zeroed(m, sizeof *order);
    size_t stay = 0, k = 0;
    for (size_t i = 0; i < n; i++) {
        left[i] = (uint16_t)stay;
        stay += index_like(news, a + i) >= 0;
    }
    for (size_t i = n; i-- > 0;)
        if (index_like(news, a + i) < 0) remove_at(w, p + i);
    int moved = 0;
    for (size_t j = 0; j < m; j++) {
        long i = index_like(olds, b + j);
        if (i < 0) continue;
        moved |= left[i] != k;
        order[k++] = left[i];
    }
    if (moved) {
        w->counts->ordered++;
        op(w, OP_ORDER, (long)p);
        u32(w, (uint32_t)k);
        for (size_t i = 0; i < k; i++) u16(w, order[i]);
    }
    for (size_t j = 0; j < m; j++) {
        long i = index_like(olds, b + j);
        if (i < 0) insert_at(w, p + j, b + j);
        else compare_at(w, p + j, a + i, b + j);
    }
    free(left);
    free(order);
}

// The children between the common prefix and suffix: `a` (old, `n`) and `b` (new, `m`), both
// starting at index `p` of the node at the writer's path.
static void middle(Writer *w, size_t p, const Roc_RocView *a, size_t n, const Roc_RocView *b, size_t m) {
    if (n == 0 && m == 0) return;
    Places olds = {0}, news = {0};
    int is_keyed = distinct(&olds, a, n) && distinct(&news, b, m);
    if (is_keyed) keyed(w, p, &olds, n, &news, m);
    free(olds.slots);
    free(news.slots);
    if (is_keyed) return;
    // By position.
    size_t k = n < m ? n : m;
    for (size_t i = 0; i < k; i++) {
        if (same_kind(a + i, b + i)) compare_at(w, p + i, a + i, b + i);
        else replace_at(w, p + i, b + i);
    }
    for (size_t i = n; i-- > k;) remove_at(w, p + i);
    for (size_t j = k; j < m; j++) insert_at(w, p + j, b + j);
}

static void compare(Writer *w, const Roc_RocView *a, const Roc_RocView *b) {
    w->counts->visited++;
    if (a->discriminant == NODE_TEXT) {
        if (!same_str(&a->payload.Text, &b->payload.Text)) {
            w->counts->texts++;
            op(w, OP_SET_TEXT, -1);
            str(w, &b->payload.Text);
        }
        return;
    }
    const Roc_RocView_Element *x = &a->payload.Element, *y = &b->payload.Element;
    compare_attrs(w, &x->attrs, &y->attrs);
    compare_listens(w, &x->on, &y->on);
    if (same_list(&x->kids, &y->kids)) { w->counts->same_lists++; return; }
    const Roc_RocView *xs = kids_of(x), *ys = kids_of(y);
    size_t n = x->kids.length, m = y->kids.length, p = 0, q = 0;
    while (p < n && p < m && same_kind(xs + p, ys + p)) p++;
    while (q < n - p && q < m - p && same_kind(xs + n - 1 - q, ys + m - 1 - q)) q++;
    for (size_t i = 0; i < q; i++) compare_at(w, n - 1 - i, xs + n - 1 - i, ys + m - 1 - i);
    middle(w, p, xs + p, n - p - q, ys + p, m - p - q);
    for (size_t i = p; i-- > 0;) compare_at(w, i, xs + i, ys + i);
}

// The patches that make `old` into `new_`: see ViewDiff.h.
size_t view_diff(const Roc_RocView *old, const Roc_RocView *new_, uint8_t *out, size_t cap, ViewDiffCounts *counts) {
    memset(counts, 0, sizeof *counts);
    Writer w = {.out = out, .n = 0, .cap = cap, .full = 0, .depth = 0, .counts = counts};
    if (!old) {
        op(&w, OP_MOUNT, -1);
        subtree(&w, new_);
    } else if (same_kind(old, new_)) {
        compare(&w, old, new_);
    } else {
        counts->replaced++;
        op(&w, OP_REPLACE, -1);
        subtree(&w, new_);
    }
    return w.full ? SIZE_MAX : w.n;
}

// Stack use: paint below the caller, call, see how far the paint went. The painting frame's array
// starts at about the caller's stack pointer; where it lay is kept, and read back without
// allocating (a large frame's stack probes would write over it).
#define PAINT 0xA5A5A5A5A5A5A5A5ull
static volatile uint8_t *painted_at;
__attribute__((noinline)) void view_stack_paint(size_t size) {
    volatile uint8_t a[size];
    for (size_t i = 0; i + 8 <= size; i += 8) *(volatile uint64_t *)(a + i) = PAINT;
    painted_at = a;
}
// How many painted bytes a call overwrote: see ViewDiff.h.
__attribute__((noinline)) size_t view_stack_painted(size_t size) {
    size_t i = 0;
    while (i + 8 <= size && *(volatile uint64_t *)(painted_at + i) == PAINT) i += 8;
    return size - i;
}

// Stack ever used, and running out of it (debug builds).

static char *stack_low(void) {
    pthread_t self = pthread_self();
    return (char *)pthread_get_stackaddr_np(self) - pthread_get_stacksize_np(self);
}

size_t view_stack_used(void) {
    size_t page = (size_t)getpagesize();
    char *top = pthread_get_stackaddr_np(pthread_self());
    char *at = (char *)(((uintptr_t)stack_low() + page - 1) / page * page);
    char touched[256];
    while (at < top) {
        size_t pages = ((size_t)(top - at) + page - 1) / page;
        if (pages > sizeof touched) pages = sizeof touched;
        if (mincore(at, pages * page, touched) != 0) return 0;
        for (size_t i = 0; i < pages; i++) {
            if (touched[i] & (MINCORE_INCORE | MINCORE_PAGED_OUT)) return (size_t)(top - (at + i * page));
        }
        at += pages * page;
    }
    return 0;
}

static struct sigaction segv_before, bus_before;
static _Thread_local bool stack_watched;

/// Says what happened if the fault is just below a watched thread's stack, then puts back what
/// handled the signal before and returns: the instruction faults again, and crashes as ever.
static void stack_ran_out(int signal, siginfo_t *info, void *context) {
    (void)context;
    char *at = info->si_addr, *low = stack_low();
    if (stack_watched && at < low + getpagesize() && at >= low - (1 << 20)) {
        static const char why[] =
            "Roc ran out of stack: a function called itself too many times, or the view is nested too deep.\n";
        (void)write(STDERR_FILENO, why, sizeof why - 1);
    }
    sigaction(signal, signal == SIGSEGV ? &segv_before : &bus_before, NULL);
}

static void catch_faults(void) {
    struct sigaction act = {.sa_sigaction = stack_ran_out, .sa_flags = SA_SIGINFO | SA_ONSTACK};
    sigemptyset(&act.sa_mask);
    sigaction(SIGSEGV, &act, &segv_before);
    sigaction(SIGBUS, &act, &bus_before);
}

void view_stack_watch(void) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    // A handler cannot run on a stack that is full: it has one of its own, for as long as the thread.
    stack_t own = {.ss_sp = malloc(SIGSTKSZ), .ss_size = SIGSTKSZ};
    if (own.ss_sp == NULL || sigaltstack(&own, NULL) != 0) return;
    stack_watched = true;
    pthread_once(&once, catch_faults);
}
