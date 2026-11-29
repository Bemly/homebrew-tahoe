import Foundation

@main
struct LibftdiCheck {
    static func main() {
        runCheck(CheckConfig(formula: "libftdi", brewName: "libftdi"))
    }
}
