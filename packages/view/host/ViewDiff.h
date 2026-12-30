// The diff of a screen drawn as plain data. It reads Roc's view only through the glue's header
// for the app being built (roc_swift_abi.h, on the include path: `Roc_RocView` and the types
// in it, each with its layout asserted), never through offsets written by hand, and never opens
// a handler's box. Its patches are those `packages/view/roc/View.roc` describes and `View.diff`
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
    uint32_t visited, same_lists, texts, attrs, listens, inserted, removed, replaced, ordered;
} ViewDiffCounts;

/// The patches that make `old` into `new_` (all of `new_` mounted when `old` is NULL), written to
/// `out`; their length, or `SIZE_MAX` when they would not fit in `cap` bytes. `counts` is set.
size_t view_diff(
    const Roc_RocView *_Nullable old, const Roc_RocView *_Nonnull new_, uint8_t *_Nonnull out, size_t cap,
    ViewDiffCounts *_Nonnull counts);

/// Tests only: paints `size` bytes of stack below the caller's frame, so that
/// `view_stack_painted(size)`, called from the same frame after a call, tells how deep it went.
void view_stack_paint(size_t size);

/// Tests only: how many of the `size` bytes `view_stack_paint` painted were overwritten since.
size_t view_stack_painted(size_t size);

/// Debug builds only: has a crash for want of stack on the calling thread say so first, on stderr.
/// Called once on a thread, before its first call into Roc. The crash itself is unchanged.
void view_stack_watch(void);

/// Debug builds only: the most bytes of its stack the calling thread has ever used, to a page. It
/// asks which pages were ever touched, so it costs a call nothing while it runs.
size_t view_stack_used(void);

#endif
