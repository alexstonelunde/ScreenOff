import Foundation

@main
enum CommandTapSequenceTests {
    static func tap(_ sequence: inout CommandTapSequence, at time: TimeInterval) -> Bool {
        precondition(!sequence.update(commandDown: true, at: time))
        return sequence.update(commandDown: false, at: time + 0.1)
    }

    static func main() {
        var sequence = CommandTapSequence()
        for index in 0..<16 {
            precondition(tap(&sequence, at: Double(index) * 0.3) == (index % 8 == 7),
                         "Only every eighth completed tap triggers recovery")
        }
        for index in 0..<7 {
            precondition(!tap(&sequence, at: 10 + Double(index) * 0.6))
        }
        precondition(!tap(&sequence, at: 14.3), "Expired sequences cannot trigger recovery")

        sequence.reset()
        for index in 0..<7 {
            precondition(!tap(&sequence, at: 20 + Double(index) * 0.3))
        }
        precondition(!sequence.update(commandDown: true, at: 22.1))
        precondition(!sequence.update(commandDown: true, at: 22.2), "Repeated down is not a tap")
        precondition(!sequence.update(commandDown: false, at: 23), "A long hold breaks the sequence")
        precondition(!sequence.update(commandDown: false, at: 23.1), "Unpaired release is ignored")
        for index in 0..<7 {
            precondition(!tap(&sequence, at: 24 + Double(index) * 0.3))
        }
        precondition(!sequence.update(commandDown: true, at: 26.1))
        sequence.reset() // Another key or modifier interrupted Command.
        precondition(!sequence.update(commandDown: false, at: 26.2))
        precondition(!tap(&sequence, at: 26.4), "A chord breaks the sequence")

        sequence.reset()
        precondition(!tap(&sequence, at: 30))
        for offset in [1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 4.0] {
            precondition(!tap(&sequence, at: 30 + offset))
        }
        precondition(tap(&sequence, at: 34.2), "Only the expired tap drops out of the timing window")
        print("PASS: Command tap timing, rearming, long holds and interruptions")
    }
}
