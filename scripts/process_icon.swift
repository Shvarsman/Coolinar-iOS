#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: process_icon.swift <input> <output.png>\n", stderr)
    exit(1)
}

let inputPath = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]

guard let nsImage = NSImage(contentsOfFile: inputPath),
      let tiffData = nsImage.tiffRepresentation,
      let srcRep = NSBitmapImageRep(data: tiffData) else {
    fputs("Failed to load image: \(inputPath)\n", stderr)
    exit(1)
}

let width = srcRep.pixelsWide
let height = srcRep.pixelsHigh

// Convert to standard RGBA8 bitmap
guard let rgbaRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: width * 4,
    bitsPerPixel: 32
), let ctx = NSGraphicsContext(bitmapImageRep: rgbaRep) else {
    fputs("Failed to create RGBA bitmap\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx
nsImage.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
NSGraphicsContext.restoreGraphicsState()

guard let data = rgbaRep.bitmapData else { exit(1) }

@inline(__always)
func isNearWhite(_ offset: Int, threshold: Int = 238) -> Bool {
    let r = Int(data[offset])
    let g = Int(data[offset + 1])
    let b = Int(data[offset + 2])
    let maxC = max(r, max(g, b))
    let minC = min(r, min(g, b))
    return minC >= threshold && (maxC - minC) <= 22
}

// Flood-fill from all 4 borders to remove ONLY exterior white background (preserving white highlights inside the icon)
var visited = [Bool](repeating: false, count: width * height)
var queue = [Int]()
queue.reserveCapacity(width * 4)

for x in 0..<width {
    let top = x
    let bottom = (height - 1) * width + x
    if isNearWhite(top * 4) { visited[top] = true; queue.append(top) }
    if isNearWhite(bottom * 4) && !visited[bottom] { visited[bottom] = true; queue.append(bottom) }
}
for y in 0..<height {
    let left = y * width
    let right = y * width + (width - 1)
    if isNearWhite(left * 4) && !visited[left] { visited[left] = true; queue.append(left) }
    if isNearWhite(right * 4) && !visited[right] { visited[right] = true; queue.append(right) }
}

var head = 0
while head < queue.count {
    let idx = queue[head]
    head += 1

    let x = idx % width
    let y = idx / width

    // Make exterior background pixel fully transparent
    data[idx * 4 + 3] = 0

    let neighbors = [
        x > 0 ? idx - 1 : -1,
        x + 1 < width ? idx + 1 : -1,
        y > 0 ? idx - width : -1,
        y + 1 < height ? idx + width : -1
    ]
    for n in neighbors where n >= 0 && !visited[n] {
        if isNearWhite(n * 4, threshold: 232) {
            visited[n] = true
            queue.append(n)
        }
    }
}

// Soften 1px anti-aliased fringe adjacent to transparent pixels
for y in 1..<(height - 1) {
    for x in 1..<(width - 1) {
        let idx = y * width + x
        let off = idx * 4
        if data[off + 3] == 0 { continue }
        let hasTransparentNeighbor =
            data[(idx - 1) * 4 + 3] == 0 ||
            data[(idx + 1) * 4 + 3] == 0 ||
            data[(idx - width) * 4 + 3] == 0 ||
            data[(idx + width) * 4 + 3] == 0
        if hasTransparentNeighbor && isNearWhite(off, threshold: 215) {
            data[off + 3] = 110
        }
    }
}

// Compute tight bounding box of non-transparent pixels
var minX = width, minY = height, maxX = -1, maxY = -1
for y in 0..<height {
    for x in 0..<width {
        let alpha = data[(y * width + x) * 4 + 3]
        if alpha > 16 {
            if x < minX { minX = x }
            if x > maxX { maxX = x }
            if y < minY { minY = y }
            if y > maxY { maxY = y }
        }
    }
}

if maxX < minX || maxY < minY {
    minX = 0; minY = 0; maxX = width - 1; maxY = height - 1
}

let cropW = maxX - minX + 1
let cropH = maxY - minY + 1

// Create 256x256 transparent canvas with ~6% margin so icon is large & crisp
let targetSize = 256
let margin: CGFloat = 14
let available = CGFloat(targetSize) - margin * 2
let scale = min(available / CGFloat(cropW), available / CGFloat(cropH))
let drawW = CGFloat(cropW) * scale
let drawH = CGFloat(cropH) * scale
let drawX = (CGFloat(targetSize) - drawW) / 2.0
let drawY = (CGFloat(targetSize) - drawH) / 2.0

guard let outRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: targetSize,
    pixelsHigh: targetSize,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: targetSize * 4,
    bitsPerPixel: 32
), let outCtx = NSGraphicsContext(bitmapImageRep: outRep),
      let cgFull = rgbaRep.cgImage else {
    fputs("Failed to create output canvas\n", stderr)
    exit(1)
}

// CGImage cropping uses top-left origin
let cropRect = CGRect(x: minX, y: minY, width: cropW, height: cropH)
guard let croppedCG = cgFull.cropping(to: cropRect) else {
    fputs("Failed to crop CGImage\n", stderr)
    exit(1)
}

let croppedNS = NSImage(cgImage: croppedCG, size: NSSize(width: cropW, height: cropH))

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = outCtx
outCtx.imageInterpolation = .high
NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: targetSize, height: targetSize).fill()
croppedNS.draw(in: NSRect(x: drawX, y: drawY, width: drawW, height: drawH))
NSGraphicsContext.restoreGraphicsState()

guard let pngData = outRep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}

try pngData.write(to: URL(fileURLWithPath: outputPath))
