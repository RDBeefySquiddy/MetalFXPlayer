import XCTest
import CoreGraphics
@testable import PlayerCore

final class VideoGeometryTests: XCTestCase {
    let screen = CGSize(width: 5120, height: 2160)
    func testFit1080pOnUltrawide() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 1920, height: 1080), drawable: screen, mode: .fit))
        XCTAssertEqual(g.outputSize, CGSize(width: 3840, height: 2160))
        XCTAssertEqual(g.destination.origin.x, 640)
        XCTAssertEqual(g.sourceUV, CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertTrue(g.benefitsFromUpscaling)
    }
    func testFillCropsBeforeUpscaling() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 1920, height: 1080), drawable: screen, mode: .fill))
        XCTAssertEqual(g.inputSize, CGSize(width: 1920, height: 810))
        XCTAssertEqual(g.outputSize, screen)
        XCTAssertEqual(g.sourceUV.origin.y, 0.125, accuracy: 0.00001)
        XCTAssertEqual(g.destination.origin, .zero)
    }
    func testUltrawideSourceUsesWholeScreen() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 2560, height: 1080), drawable: screen, mode: .fit))
        XCTAssertEqual(g.outputSize, screen)
    }
    func testDownscaleBypassesMetalFX() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 3840, height: 2160), drawable: CGSize(width: 1920, height: 1080), mode: .fit))
        XCTAssertFalse(g.benefitsFromUpscaling)
    }
    func testOutputCapRetainsAspect() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 1280, height: 720), drawable: screen, mode: .fill, target: .hd))
        XCTAssertEqual(g.outputSize, CGSize(width: 1920, height: 810))
        XCTAssertEqual(g.destination.size, screen)
    }
    func testEncodedLetterboxTrim() throws {
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 1920, height: 1080), drawable: screen, mode: .fit, trimVertical: 0.125))
        XCTAssertEqual(g.inputSize, CGSize(width: 1920, height: 810))
        XCTAssertEqual(g.outputSize, screen)
    }
    func testInvalidAndPortraitSizes() throws {
        XCTAssertNil(VideoGeometry.calculate(source: .zero, drawable: screen, mode: .fit))
        XCTAssertNil(VideoGeometry.calculate(source: CGSize(width: CGFloat.infinity, height: 10), drawable: screen, mode: .fit))
        let g = try XCTUnwrap(VideoGeometry.calculate(source: CGSize(width: 1080, height: 1920), drawable: screen, mode: .fit))
        XCTAssertEqual(g.outputSize.height, 2160)
        XCTAssertLessThan(g.outputSize.width, 1216)
    }
}
