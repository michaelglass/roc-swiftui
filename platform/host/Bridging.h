// What the platform's Swift host sees of C: the app's generated glue (on the include path) and
// the view package's diff, which `RocThread`'s debug stack probe uses (packages/view/host).
#include "roc_swift_abi.h"
#include "ViewDiff.h"
