#import "Renderer.h"
#import <ScreenSaver/ScreenSaver.h>
#import <simd/simd.h>
#import <os/log.h>

typedef struct {
    float position[2], uv[2];
    unsigned char color[4];
    float normal[3];
} WaterVertex;
_Static_assert(sizeof(WaterVertex)==32,"Metal vertex layout");

static id<MTLTexture> textureFromImage(id<MTLDevice> device, CGImageRef image)
{
    if(!image) return nil;
    NSUInteger width=CGImageGetWidth(image), height=CGImageGetHeight(image);
    NSUInteger stride=width*4;
    NSMutableData *data=[NSMutableData dataWithLength:stride*height];
    CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context=CGBitmapContextCreate(data.mutableBytes,width,height,8,stride,space,
        kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if(!context) return nil;
    CGContextDrawImage(context,CGRectMake(0,0,width,height),image);
    CGContextRelease(context);
    MTLTextureDescriptor *descriptor=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:
        MTLPixelFormatRGBA8Unorm width:width height:height mipmapped:NO];
    descriptor.storageMode=MTLStorageModeShared;
    id<MTLTexture> texture=[device newTextureWithDescriptor:descriptor];
    [texture replaceRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0
        withBytes:data.bytes bytesPerRow:stride];
    return [texture autorelease];
}

static int compareDouble(const void *a,const void *b) {
    double left=*(const double *)a,right=*(const double *)b;
    return (left>right)-(left<right);
}

@implementation LWMetalRenderer {
    MTKView *_view;
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _pipeline;
    id<MTLTexture> _background,_reflection;
    id<MTLBuffer> _indices,_vertices[3];
    dispatch_semaphore_t _available;
    NSUInteger _frame;
    NSUInteger _vertexCount,_indexCount,_slot,_dropped,_errors,_presentCount,_gpuCount;
    double _presentation[2048],_gpuTimes[2048];
}

- (instancetype)initWithParent:(NSView *)parent background:(NSBitmapImageRep *)background
    reflection:(NSBitmapImageRep *)reflection shader:(NSString *)shader columns:(int)columns rows:(int)rows
{
    self=[super init];
    if(!self) return nil;
    id<MTLDevice> device=MTLCreateSystemDefaultDevice();
    if(!device || !shader) { [self release]; return nil; }
    _view=[[MTKView alloc] initWithFrame:parent.bounds device:device];
    _view.paused=YES;
    if(getenv("LOTSA_REFERENCE")) _view.framebufferOnly=NO;
    _view.enableSetNeedsDisplay=NO;
    _view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    _view.clearColor=MTLClearColorMake(0,0,0,1);
    _queue=[device newCommandQueue];
    _available=dispatch_semaphore_create(3);

    NSError *error=nil;
    id<MTLLibrary> library=[device newLibraryWithSource:shader options:nil error:&error];
    MTLRenderPipelineDescriptor *pipeline=[[[MTLRenderPipelineDescriptor alloc] init] autorelease];
    pipeline.vertexFunction=[[library newFunctionWithName:@"waterVertex"] autorelease];
    pipeline.fragmentFunction=[[library newFunctionWithName:@"waterFragment"] autorelease];
    pipeline.colorAttachments[0].pixelFormat=_view.colorPixelFormat;
    if(library) _pipeline=[device newRenderPipelineStateWithDescriptor:pipeline error:&error];
    [library release];

    _background=[textureFromImage(device,background.CGImage) retain];
    _reflection=[textureFromImage(device,reflection.CGImage) retain];
    if(!_pipeline || !_background || !_reflection) {
        NSLog(@"LotsaWater Metal setup: %@",error);
        [self release];
        return nil;
    }

    _vertexCount=columns*rows;
    _indexCount=(columns-1)*(rows-1)*6;
    _indices=[device newBufferWithLength:_indexCount*sizeof(uint16_t) options:MTLResourceStorageModeShared];
    uint16_t *indices=_indices.contents;
    for(int y=0;y<rows-1;y++) for(int x=0;x<columns-1;x++) {
        uint16_t a=y*columns+x, b=a+columns;
        *indices++=a; *indices++=b; *indices++=a+1;
        *indices++=a+1; *indices++=b; *indices++=b+1;
    }
    for(int slot=0;slot<3;slot++)
        _vertices[slot]=[device newBufferWithLength:_vertexCount*sizeof(WaterVertex) options:MTLResourceStorageModeShared];
    [parent addSubview:_view];
    os_log(OS_LOG_DEFAULT,"LotsaWater Metal started %{public}.0f x %{public}.0f, preview %{public}d",
        parent.bounds.size.width,parent.bounds.size.height,[(ScreenSaverView *)parent isPreview]);
    return self;
}

- (void)drawPositions:(const void *)positions uv:(const void *)uv colors:(const void *)colors
    normals:(const void *)normals scaleX:(float)x scaleY:(float)y waterWidth:(float)width waterHeight:(float)height
{
    if(dispatch_semaphore_wait(_available,DISPATCH_TIME_NOW)) { _dropped++; return; }
    @autoreleasepool {
        CAMetalLayer *layer=(CAMetalLayer *)_view.layer;
        id<CAMetalDrawable> drawable=[layer nextDrawable];
        if(!drawable) { _dropped++; dispatch_semaphore_signal(_available); return; }
        MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
        pass.colorAttachments[0].texture=drawable.texture;
        pass.colorAttachments[0].loadAction=MTLLoadActionClear;
        pass.colorAttachments[0].storeAction=MTLStoreActionStore;
        pass.colorAttachments[0].clearColor=_view.clearColor;
        id<MTLBuffer> buffer=_vertices[_slot++%3];
        WaterVertex *vertices=buffer.contents;
        for(NSUInteger i=0;i<_vertexCount;i++) {
            memcpy(vertices[i].position,(const float *)positions+2*i,8);
            memcpy(vertices[i].uv,(const float *)uv+2*i,8);
            memcpy(vertices[i].color,(const unsigned char *)colors+4*i,4);
            memcpy(vertices[i].normal,(const float *)normals+3*i,12);
        }
        vector_float4 geometry={x,y,width,height};
        id<MTLCommandBuffer> command=[_queue commandBuffer];
        id<MTLRenderCommandEncoder> encoder=[command renderCommandEncoderWithDescriptor:pass];
        [encoder setRenderPipelineState:_pipeline];
        [encoder setVertexBuffer:buffer offset:0 atIndex:0];
        [encoder setVertexBytes:&geometry length:sizeof(geometry) atIndex:1];
        [encoder setFragmentTexture:_background atIndex:0];
        [encoder setFragmentTexture:_reflection atIndex:1];
        [encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:_indexCount indexType:MTLIndexTypeUInt16
            indexBuffer:_indices indexBufferOffset:0];
        [encoder endEncoding];
        NSUInteger presentedWidth=drawable.texture.width;
        NSUInteger presentedHeight=drawable.texture.height;
        [drawable addPresentedHandler:^(id<MTLDrawable> frame) {
            @synchronized(self) {
                if(frame.presentedTime<=0 || _presentCount>=2048) return;
                _presentation[_presentCount++]=frame.presentedTime;
                if(_presentCount==1) {
                    os_log(OS_LOG_DEFAULT,"LotsaWater Metal first drawable %{public}lu x %{public}lu",
                        (unsigned long)presentedWidth,(unsigned long)presentedHeight);
                } else if(_presentCount==120) {
                    double timestamps[120];
                    memcpy(timestamps,_presentation,sizeof(timestamps));
                    qsort(timestamps,120,sizeof(double),compareDouble);
                    NSUInteger late=0;
                    double worst=0;
                    for(NSUInteger i=1;i<120;i++) {
                        double ms=1000*(timestamps[i]-timestamps[i-1]);
                        if(ms>20) late++;
                        if(ms>worst) worst=ms;
                    }
                    os_log(OS_LOG_DEFAULT,"LotsaWater Metal first 120 frames %{public}lu x %{public}lu: %{public}lu intervals >20ms, max %{public}.2f ms, GPU errors %{public}lu",
                        (unsigned long)presentedWidth,(unsigned long)presentedHeight,(unsigned long)late,worst,(unsigned long)_errors);
                }
            }
        }];
        [command addCompletedHandler:^(id<MTLCommandBuffer> done) {
            @synchronized(self) {
                if(done.status==MTLCommandBufferStatusError) _errors++;
                if(done.GPUEndTime>done.GPUStartTime && _gpuCount<2048)
                    _gpuTimes[_gpuCount++]=1000*(done.GPUEndTime-done.GPUStartTime);
            }
            dispatch_semaphore_signal(_available);
        }];
        NSUInteger frame=++_frame;
        const char *reference=getenv("LOTSA_REFERENCE");
        id<MTLBuffer> readback=nil;
        NSUInteger stride=drawable.texture.width*4;
        if(reference && (frame==1 || frame==120 || frame==240)) {
            readback=[[_view.device newBufferWithLength:stride*drawable.texture.height options:MTLResourceStorageModeShared] autorelease];
            id<MTLBlitCommandEncoder> blit=[command blitCommandEncoder];
            [blit copyFromTexture:drawable.texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
                sourceSize:MTLSizeMake(drawable.texture.width,drawable.texture.height,1) toBuffer:readback
                destinationOffset:0 destinationBytesPerRow:stride destinationBytesPerImage:stride*drawable.texture.height];
            [blit endEncoding];
        }
        [command presentDrawable:drawable];
        [command commit];
        if(readback) {
            [command waitUntilCompleted];
            NSString *path=[NSString stringWithFormat:@"%s/metal-%lu.bgra",reference,(unsigned long)frame];
            [[NSData dataWithBytes:readback.contents length:readback.length] writeToFile:path atomically:YES];
        }
    }
}

- (void)finish
{
    @synchronized(self) {
        qsort(_presentation,_presentCount,sizeof(double),compareDouble);
        double intervals[2048];
        NSUInteger count=0,late=0;
        for(NSUInteger i=1;i<_presentCount;i++) {
            double ms=1000*(_presentation[i]-_presentation[i-1]);
            if(ms>0) intervals[count++]=ms;
            if(ms>20) late++;
        }
        qsort(intervals,count,sizeof(double),compareDouble);
        qsort(_gpuTimes,_gpuCount,sizeof(double),compareDouble);
        fprintf(stderr,"Metal %.0f x %.0f: %lu presented, %lu intervals >20ms, %lu skipped, %lu GPU errors, presentation p95 %.2fms max %.2fms, GPU p95 %.2fms\n",
            _view.drawableSize.width,_view.drawableSize.height,(unsigned long)_presentCount,(unsigned long)late,
            (unsigned long)_dropped,(unsigned long)_errors,count?intervals[(count-1)*95/100]:0,
            count?intervals[count-1]:0,_gpuCount?_gpuTimes[(_gpuCount-1)*95/100]:0);
    }
    os_log(OS_LOG_DEFAULT,"LotsaWater Metal stopped %{public}.0f x %{public}.0f, %{public}lu presented, %{public}lu GPU errors",
        _view.drawableSize.width,_view.drawableSize.height,(unsigned long)_presentCount,(unsigned long)_errors);
    [_view removeFromSuperview];
}

- (void)dealloc {
    [_view release]; [_queue release]; [_pipeline release];
    [_background release]; [_reflection release]; [_indices release];
    for(int slot=0;slot<3;slot++) [_vertices[slot] release];
    if(_available) dispatch_release(_available);
    [super dealloc];
}
@end
