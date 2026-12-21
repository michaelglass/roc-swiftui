// The diff of a screen drawn as plain data. It reads Roc's tree only through the glue's header
// for the app being built (roc_swift_abi.h, on the include path: `Roc_Tree_Node` and the types
// in it, each with its layout asserted), never through offsets written by hand, and never opens
// a handler's box. Its patches are those `packages/tree/roc/Tree.roc` describes and `Tree.diff`
// writes: the same bytes, op for op.
#ifndef TREE_DIFF_H
#define TREE_DIFF_H

// The generated header defines a `static` guarded wrapper for every provided function, for
// Swift; a C file that calls none of them would warn of each (a boundary: generated code).
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "roc_swift_abi.h"
#pragma clang diagnostic pop

/// What a diff did: nodes compared, lists skipped as one allocation, and the ops written by kind.
typedef struct {
    uint32_t visited, same_lists, texts, attrs, listens, inserted, removed, replaced;
} TreeDiffCounts;

/// The patches that make `old` into `new_` (all of `new_` mounted when `old` is NULL), written to
/// `out`; their length, or `SIZE_MAX` when they would not fit in `cap` bytes. `counts` is set.
size_t tree_diff(
    const Roc_Tree_Node *_Nullable old, const Roc_Tree_Node *_Nonnull new_, uint8_t *_Nonnull out, size_t cap,
    TreeDiffCounts *_Nonnull counts);

/// Tests only: paints `size` bytes of stack below the caller's frame, so that
/// `tree_stack_painted(size)`, called from the same frame after a call, tells how deep it went.
void tree_stack_paint(size_t size);

/// Tests only: how many of the `size` bytes `tree_stack_paint` painted were overwritten since.
size_t tree_stack_painted(size_t size);

#endif
