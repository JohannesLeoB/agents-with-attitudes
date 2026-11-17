public enum ListWindowEngine {
    public static func spacer(count: Int, window: Int, estimate: Double) -> Double {
        Double(max(0, count - window)) * estimate
    }

    public static func remaining(content: Double, offset: Double, container: Double, spacer: Double) -> Double {
        content - spacer - offset - container
    }
}
