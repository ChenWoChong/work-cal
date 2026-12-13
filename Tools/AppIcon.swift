import SwiftUI

let artwork = NSImage(contentsOfFile: CommandLine.arguments[1])!
let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let icon = Image(nsImage: artwork)
    .resizable()
    .frame(width: 824, height: 824)
    .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
    .frame(width: 1024, height: 1024)
let renderer = ImageRenderer(content: icon)
var images: [[String: String]] = []

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        renderer.scale = CGFloat(size * scale) / 1024
        let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
        let suffix = scale == 2 ? "@2x" : ""
        let file = output.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try bitmap.representation(using: .png, properties: [:])!.write(to: file)
        images.append(["filename": file.lastPathComponent, "idiom": "mac",
                       "size": "\(size)x\(size)", "scale": "\(scale)x"])
    }
}

if output.pathExtension == "appiconset" {
    let catalog: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
    try JSONSerialization.data(withJSONObject: catalog).write(to: output.appendingPathComponent("Contents.json"))
}
