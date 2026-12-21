// What the platform's Swift host sees of C: the app's generated glue (on the include path) and
// the tree package's diff, which `RocThread`'s debug stack probe uses (packages/tree/host).
#include "roc_swift_abi.h"
#include "TreeDiff.h"
