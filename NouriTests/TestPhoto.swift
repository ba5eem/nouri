import UIKit

/// Small real JPEGs for tests: restore now checks that a photo is an image (#149), so placeholder bytes won't do.
enum TestPhoto {
    static func jpeg(_ color: UIColor, width: CGFloat = 8, height: CGFloat = 8) -> Data {
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return image.jpegData(compressionQuality: 0.8)!
    }

    static let red = jpeg(.red)
    static let blue = jpeg(.blue)
}
