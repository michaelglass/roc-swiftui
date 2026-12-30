# Sourced by the tests that compile the platform's host on the Mac: `host`, its Swift files for the
# glue in $work. The live services are not among them (platform/live), some of which need iOS: a test names
# the live ones it runs. Needs $platform, $root and $work.
host=("$work/RocGlue.swift" "$root/packages/view/host/ViewPatch.swift" "$root/packages/view/host/LazyParts.swift" "$root/packages/view/host/RocThread.swift" "$platform"/host/*.swift)
