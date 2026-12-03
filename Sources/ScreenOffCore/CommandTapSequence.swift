import Foundation

struct CommandTapSequence {
    private var pressedAt: TimeInterval?
    private var tapStarts: [TimeInterval] = []

    mutating func update(commandDown: Bool, at time: TimeInterval) -> Bool {
        if commandDown {
            if pressedAt == nil { pressedAt = time }
            return false
        }
        guard let press = pressedAt else { return false }
        pressedAt = nil
        guard time >= press, time - press <= 0.5 else {
            reset()
            return false
        }
        tapStarts.removeAll { $0 > press || time - $0 > 4 }
        tapStarts.append(press)
        guard tapStarts.count == 8 else { return false }
        reset()
        return true
    }

    mutating func reset() { self = CommandTapSequence() }
}
