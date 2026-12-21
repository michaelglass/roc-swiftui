# Sourced by the tests that compile the platform's host on the Mac: `host`, its Swift files for the
# glue in $work. That is every file of platform/host but the live services (Live*.swift), some of
# which need iOS: a test names the live ones it runs. Needs $platform, $root and $work.
host=("$work/RocGlue.swift" "$root/packages/tree/host/TreePatch.swift" "$root/packages/tree/host/RocThread.swift")
for file in "$platform"/host/*.swift; do
    case "$(basename "$file")" in Live*) ;; *) host+=("$file") ;; esac
done
