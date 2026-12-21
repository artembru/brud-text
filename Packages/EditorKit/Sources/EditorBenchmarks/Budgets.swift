/// Performance budgets from docs/architecture/overview.md, in milliseconds.
/// A frame at 60 Hz is 16.7 ms; "no dropped frames" means p95 under one frame.
enum Budget {
    static let openLargeFile = 1000.0
    static let frame = 16.0
    /// Not in the overview; guards against the multi-second stalls decision
    /// 0004 measured for contiguous layout and TextKit 2.
    static let jumpToEnd = 250.0
}
