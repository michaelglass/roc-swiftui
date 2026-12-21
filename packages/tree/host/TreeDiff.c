// See TreeDiff.h. It reads the glue's types, with a keyed middle and the events a node hears
// compared by name.
#include "TreeDiff.h"

#include <assert.h>
#include <string.h>

// The tags of `Tree.Node`, numbered as Roc numbers them (by name). A host's tests that hold
// the C diff's bytes against `Tree.diff`'s fail if these move.
enum { NODE_ELEMENT = 0, NODE_TEXT = 1 };
enum { OP_MOUNT = 1, OP_INSERT = 2, OP_REMOVE = 3, OP_REPLACE = 4, OP_SET_ATTR = 5, OP_REMOVE_ATTR = 6, OP_SET_TEXT = 7, OP_SET_LISTENS = 8 };

typedef struct {
    uint8_t *out;
    size_t n, cap;
    int full;
    uint16_t path[255];
    uint8_t depth;
    TreeDiffCounts *counts;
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
static void str(Writer *w, const RocStr *s) {
    size_t n = str_len(s);
    u32(w, (uint32_t)n);
    raw(w, str_bytes(s), n);
}
// An op's head: its kind and the path, with `last` appended when it is not -1.
static void op(Writer *w, uint8_t kind, long last) {
    u8(w, kind);
    u8(w, (uint8_t)(w->depth + (last >= 0)));
    for (uint8_t i = 0; i < w->depth; i++) {
        uint8_t b[2] = {(uint8_t)w->path[i], (uint8_t)(w->path[i] >> 8)};
        raw(w, b, 2);
    }
    if (last >= 0) {
        uint8_t b[2] = {(uint8_t)last, (uint8_t)(last >> 8)};
        raw(w, b, 2);
    }
}

static const Roc_Tree_Node *kids_of(const Roc_Tree_Node_Element *e) { return (const Roc_Tree_Node *)e->kids.elements; }

// `node` and everything in it, root first.
static void subtree(Writer *w, const Roc_Tree_Node *node) {
    if (node->discriminant == NODE_TEXT) {
        u8(w, 1);
        str(w, &node->payload.Text);
        return;
    }
    const Roc_Tree_Node_Element *e = &node->payload.Element;
    u8(w, 0);
    str(w, &e->tag);
    str(w, &e->key);
    const Roc_Tree_Node_Element_Attrs *a = (const Roc_Tree_Node_Element_Attrs *)e->attrs.elements;
    u32(w, (uint32_t)e->attrs.length);
    for (size_t i = 0; i < e->attrs.length; i++) {
        str(w, &a[i]._0);
        str(w, &a[i]._1);
    }
    const Roc_Tree_Listen *l = (const Roc_Tree_Listen *)e->on.elements;
    u32(w, (uint32_t)e->on.length);
    for (size_t i = 0; i < e->on.length; i++) str(w, &l[i].event);
    u32(w, (uint32_t)e->kids.length);
    for (size_t i = 0; i < e->kids.length; i++) subtree(w, kids_of(e) + i);
}

// Whether two nodes are the same node in their lists: both texts, or elements of one tag and key.
static int same_kind(const Roc_Tree_Node *a, const Roc_Tree_Node *b) {
    if (a->discriminant != b->discriminant) return 0;
    if (a->discriminant == NODE_TEXT) return 1;
    return same_str(&a->payload.Element.tag, &b->payload.Element.tag) && same_str(&a->payload.Element.key, &b->payload.Element.key);
}

static const Roc_Tree_Node_Element_Attrs *named(const RocList *in, const RocStr *name) {
    const Roc_Tree_Node_Element_Attrs *a = (const Roc_Tree_Node_Element_Attrs *)in->elements;
    for (size_t i = 0; i < in->length; i++)
        if (same_str(&a[i]._0, name)) return a + i;
    return NULL;
}

static void set_attr(Writer *w, const Roc_Tree_Node_Element_Attrs *a) {
    w->counts->attrs++;
    op(w, OP_SET_ATTR, -1);
    str(w, &a->_0);
    str(w, &a->_1);
}

static void compare_attrs(Writer *w, const RocList *x, const RocList *y) {
    if (same_list(x, y)) { w->counts->same_lists++; return; }
    const Roc_Tree_Node_Element_Attrs *a = (const Roc_Tree_Node_Element_Attrs *)x->elements;
    const Roc_Tree_Node_Element_Attrs *b = (const Roc_Tree_Node_Element_Attrs *)y->elements;
    int lined_up = x->length == y->length;
    for (size_t i = 0; lined_up && i < y->length; i++) lined_up = same_str(&a[i]._0, &b[i]._0);
    for (size_t i = 0; i < y->length; i++) {
        const Roc_Tree_Node_Element_Attrs *was = lined_up ? a + i : named(x, &b[i]._0);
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
    const Roc_Tree_Listen *a = (const Roc_Tree_Listen *)x->elements, *b = (const Roc_Tree_Listen *)y->elements;
    int same = x->length == y->length;
    for (size_t i = 0; same && i < y->length; i++) same = same_str(&a[i].event, &b[i].event);
    if (same) return;
    w->counts->listens++;
    op(w, OP_SET_LISTENS, -1);
    u32(w, (uint32_t)y->length);
    for (size_t i = 0; i < y->length; i++) str(w, &b[i].event);
}

static void compare(Writer *w, const Roc_Tree_Node *a, const Roc_Tree_Node *b);

// Compares `a` with `b`, the child at `index` of the node at the writer's path.
static void compare_at(Writer *w, size_t index, const Roc_Tree_Node *a, const Roc_Tree_Node *b) {
    w->path[w->depth++] = (uint16_t)index;
    compare(w, a, b);
    w->depth--;
}
static void insert_at(Writer *w, size_t index, const Roc_Tree_Node *b) {
    w->counts->inserted++;
    op(w, OP_INSERT, (long)index);
    subtree(w, b);
}
static void remove_at(Writer *w, size_t index) {
    w->counts->removed++;
    op(w, OP_REMOVE, (long)index);
}
static void replace_at(Writer *w, size_t index, const Roc_Tree_Node *b) {
    w->counts->replaced++;
    op(w, OP_REPLACE, (long)index);
    subtree(w, b);
}

// Whether a list's nodes are all different nodes (no tag and key twice, no two texts).
static int distinct(const Roc_Tree_Node *xs, size_t n) {
    for (size_t i = 0; i < n; i++)
        for (size_t j = i + 1; j < n; j++)
            if (same_kind(xs + i, xs + j)) {
                // A key given twice is a mistake in the view: fail a debug build. (Untagged
                // siblings repeat their identity legitimately, and are matched by position.)
                assert(xs[i].discriminant == NODE_TEXT || str_len(&xs[i].payload.Element.key) == 0);
                return 0;
            }
    return 1;
}
static long index_like(const Roc_Tree_Node *xs, size_t n, const Roc_Tree_Node *like) {
    for (size_t i = 0; i < n; i++)
        if (same_kind(xs + i, like)) return (long)i;
    return -1;
}

// The children between the common prefix and suffix: `a` (old, `n`) and `b` (new, `m`), both
// starting at index `p` of the node at the writer's path.
static void middle(Writer *w, size_t p, const Roc_Tree_Node *a, size_t n, const Roc_Tree_Node *b, size_t m) {
    if (distinct(a, n) && distinct(b, m)) {
        // Keyed: the nodes in both keep their order, or the whole middle is replaced.
        long last = -1;
        int ordered = 1;
        for (size_t j = 0; j < m && ordered; j++) {
            long i = index_like(a, n, b + j);
            if (i >= 0) { ordered = i > last; last = i; }
        }
        if (!ordered) {
            w->counts->replaced++;
            for (size_t i = n; i-- > 0;) remove_at(w, p + i);
            for (size_t j = 0; j < m; j++) insert_at(w, p + j, b + j);
            return;
        }
        for (size_t i = n; i-- > 0;)
            if (index_like(b, m, a + i) < 0) remove_at(w, p + i);
        for (size_t j = 0; j < m; j++) {
            long i = index_like(a, n, b + j);
            if (i < 0) insert_at(w, p + j, b + j);
            else compare_at(w, p + j, a + i, b + j);
        }
        return;
    }
    // By position.
    size_t k = n < m ? n : m;
    for (size_t i = 0; i < k; i++) {
        if (same_kind(a + i, b + i)) compare_at(w, p + i, a + i, b + i);
        else replace_at(w, p + i, b + i);
    }
    for (size_t i = n; i-- > k;) remove_at(w, p + i);
    for (size_t j = k; j < m; j++) insert_at(w, p + j, b + j);
}

static void compare(Writer *w, const Roc_Tree_Node *a, const Roc_Tree_Node *b) {
    w->counts->visited++;
    if (a->discriminant == NODE_TEXT) {
        if (!same_str(&a->payload.Text, &b->payload.Text)) {
            w->counts->texts++;
            op(w, OP_SET_TEXT, -1);
            str(w, &b->payload.Text);
        }
        return;
    }
    const Roc_Tree_Node_Element *x = &a->payload.Element, *y = &b->payload.Element;
    compare_attrs(w, &x->attrs, &y->attrs);
    compare_listens(w, &x->on, &y->on);
    if (same_list(&x->kids, &y->kids)) { w->counts->same_lists++; return; }
    const Roc_Tree_Node *xs = kids_of(x), *ys = kids_of(y);
    size_t n = x->kids.length, m = y->kids.length, p = 0, q = 0;
    while (p < n && p < m && same_kind(xs + p, ys + p)) p++;
    while (q < n - p && q < m - p && same_kind(xs + n - 1 - q, ys + m - 1 - q)) q++;
    for (size_t i = 0; i < q; i++) compare_at(w, n - 1 - i, xs + n - 1 - i, ys + m - 1 - i);
    middle(w, p, xs + p, n - p - q, ys + p, m - p - q);
    for (size_t i = p; i-- > 0;) compare_at(w, i, xs + i, ys + i);
}

// The patches that make `old` into `new_`: see TreeDiff.h.
size_t tree_diff(const Roc_Tree_Node *old, const Roc_Tree_Node *new_, uint8_t *out, size_t cap, TreeDiffCounts *counts) {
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
__attribute__((noinline)) void tree_stack_paint(size_t size) {
    volatile uint8_t a[size];
    for (size_t i = 0; i + 8 <= size; i += 8) *(volatile uint64_t *)(a + i) = PAINT;
    painted_at = a;
}
// How many painted bytes a call overwrote: see TreeDiff.h.
__attribute__((noinline)) size_t tree_stack_painted(size_t size) {
    size_t i = 0;
    while (i + 8 <= size && *(volatile uint64_t *)(painted_at + i) == PAINT) i += 8;
    return size - i;
}
