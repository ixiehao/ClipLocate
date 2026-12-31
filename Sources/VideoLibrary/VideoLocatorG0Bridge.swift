#if NFP_LIBMPV_COMPATIBILITY
import AppKit
import NextFramePlayerKit

enum VideoLocatorG0Bridge {
    static func image(_ selection:HostFrameSelection)->NSImage? {
        guard let image=selection.makeImage() else{return nil}
        return NSImage(cgImage:image,size:NSSize(width:selection.width,height:selection.height))
    }
}

#endif
