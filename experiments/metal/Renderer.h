#import <MetalKit/MetalKit.h>
@interface LWMetalRenderer : NSObject
- (instancetype)initWithParent:(NSView *)parent background:(NSBitmapImageRep *)background
    reflection:(NSBitmapImageRep *)reflection shader:(NSString *)shader columns:(int)columns rows:(int)rows;
- (void)drawPositions:(const void *)positions uv:(const void *)uv colors:(const void *)colors
    normals:(const void *)normals scaleX:(float)x scaleY:(float)y waterWidth:(float)width waterHeight:(float)height;
- (void)finish;
@end
