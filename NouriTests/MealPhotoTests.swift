import UIKit
import XCTest
@testable import Nouri

/// From PR #43: stored photos are measured in real pixels, whatever the image's scale (#39).
final class MealPhotoTests: XCTestCase {
    @MainActor
    func testResizedJPEGUsesPixelDimensionsRegardlessOfImageScale() throws {
        let source = image(width: 600, height: 300, scale: 3)  // 1800 × 900 pixels
        let data = try XCTUnwrap(source.mealPhotoData())
        let result = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(result.width, 1024)
        XCTAssertEqual(result.height, 512)
    }

    @MainActor
    func testSmallPortraitJPEGIsNotUpscaled() throws {
        let source = image(width: 40, height: 80, scale: 2)  // 80 × 160 pixels
        let data = try XCTUnwrap(source.mealPhotoData())
        let result = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(result.width, 80)
        XCTAssertEqual(result.height, 160)
    }

    @MainActor
    private func image(width: CGFloat, height: CGFloat, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { renderer in
            renderer.cgContext.setFillColor(UIColor.blue.cgColor)
            renderer.cgContext.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
