#ifndef ROC_CLEARED_H
#define ROC_CLEARED_H

/// The largest allocation `roc_alloc` clears, in bytes: large enough for a function and what it was given,
/// whose memory is compared (LazyParts.swift). An app's own `roc_alloc` must clear these too.
#define ROC_CLEARED 512

#endif
