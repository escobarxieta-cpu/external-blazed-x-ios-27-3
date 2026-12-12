import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
chunks = root / ".aura" / "chunks"

plan = {
    "ThreeOneOSFive/views/DesignSystem.swift": ["ds.00", "ds.rest", "ds.login"],
    "ThreeOneOSFive/ContentView.swift": ["cv.a", "cv.b"],
    "ThreeOneOSFive/App.swift": ["app.00"],
    "ThreeOneOSFive/views/OnboardingView.swift": ["ob.00"],
}

for target, parts in plan.items():
    data = b"".join((chunks / part).read_bytes() for part in parts)
    destination = root / target
    if not destination.exists():
        sys.exit("missing target: " + target)
    destination.write_bytes(data)
    print("wrote %s (%d bytes)" % (target, len(data)))
