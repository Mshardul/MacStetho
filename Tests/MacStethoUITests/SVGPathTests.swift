import CoreGraphics
import MacStethoUI
import SwiftUI
import Testing

private let drawings: [(String, CGRect)] = [
    ("M10 10h20v30h-20z", CGRect(x: 10, y: 10, width: 20, height: 30)),
    ("M0 0L10 0l0 10H0V0Z", CGRect(x: 0, y: 0, width: 10, height: 10)),
    ("M0 10a10 10 0 0 1 20 0", CGRect(x: 0, y: 0, width: 20, height: 10)),
    ("M0 10a10 10 0 0 0 20 0", CGRect(x: 0, y: 10, width: 20, height: 10)),
    ("M0 0q10 20 20 0t20 0", CGRect(x: 0, y: -10, width: 40, height: 20)),
    ("M0 0c0 20 20 20 20 0s20-20 20 0", CGRect(x: 0, y: -15, width: 40, height: 30)),
]

@Test(arguments: drawings)
func pathsMatchTheirDrawing(svg: String, bounds: CGRect) {
    let found = Path(svg: svg).cgPath.boundingBoxOfPath
    #expect(abs(found.minX - bounds.minX) < 0.1 && abs(found.minY - bounds.minY) < 0.1)
    #expect(abs(found.width - bounds.width) < 0.1 && abs(found.height - bounds.height) < 0.1)
}
