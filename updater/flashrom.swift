import Foundation

@main
struct FlashromCheck {
    static func main() {
        runCheck(CheckConfig(formula: "flashrom", brewName: "flashrom"))
    }
}
