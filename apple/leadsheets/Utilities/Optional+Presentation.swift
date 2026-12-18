extension Optional {
    /// Whether there's a value, for an alert or sheet that shows it. Closing the alert or sheet clears the value.
    nonisolated var isPresented: Bool {
        get { self != nil }
        set {
            if !newValue {
                self = nil
            }
        }
    }
}
