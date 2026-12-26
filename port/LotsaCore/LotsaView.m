#import "LotsaView.h"

#import <sys/time.h>



@implementation LotsaView

-(id)initWithFrame:(NSRect)frame isPreview:(BOOL)preview useGL:(BOOL)usegl
{
	if((self=[super initWithFrame:frame isPreview:preview]))
	{
		ispreview=preview;

		savername=nil;
		configname=nil;
		clockpopup=nil;

		screen_w=(int)frame.size.width;
		screen_h=(int)frame.size.height;

		prevtime=starttime=0;

		if(usegl)
		{
			NSOpenGLPixelFormatAttribute attrs[]={
                NSOpenGLPFAOpenGLProfile, NSOpenGLProfileVersionLegacy,
                NSOpenGLPFADoubleBuffer,
                NSOpenGLPFAAccelerated,
                0
            };
            NSOpenGLPixelFormat *format=[[[NSOpenGLPixelFormat alloc] initWithAttributes:attrs] autorelease];
            if(!format)
            {
                [self release];
                return nil;
            }
            view=[[[NSOpenGLView alloc] initWithFrame:NSMakeRect(0,0,frame.size.width,frame.size.height) pixelFormat:format] autorelease];

			if(view)
			{
				[self setAutoresizesSubviews:YES];
				[self addSubview:view];
				[view prepareOpenGL];

				[[view openGLContext] makeCurrentContext];

				GLint val=1;
				[[view openGLContext] setValues:&val forParameter:NSOpenGLCPSwapInterval];

				[NSOpenGLContext clearCurrentContext];

				if(![[self class] performGammaFade]) [view setHidden:YES];
			}
			else NSLog(@"Error: %@ failed to initialize NSOpenGLView!",[self description]);
		}
		else
		{
			view=nil;
		}
    }

    return self;
}

-(void)dealloc
{
	[configname release];
	[self removeClock];

	[super dealloc];
}

-(void)removeClock
{
    [clockTimer invalidate];
    clockTimer=nil;
    [clockView removeFromSuperview];
    clockView=nil;
}

-(void)startAnimation
{
    [super startAnimation];
    [view setHidden:NO];

    ScreenSaverDefaults *defaults=[self defaults];
    [self startAnimationWithDefaults:defaults];
    prevtime=starttime=0;

    NSInteger clockSize=[defaults integerForKey:@"clockSize"];
    if(ispreview || clockSize<=0 || clockView) return;

    CGFloat divider=clockSize==1 ? 40 : clockSize==2 ? 24 : 16;
    CGFloat pointSize=MAX(10,screen_w/divider);
    NSFont *font=[NSFont fontWithName:@"Futura-CondensedExtraBold" size:pointSize]
        ?: [NSFont monospacedDigitSystemFontOfSize:pointSize weight:NSFontWeightBold];
    LotsaClockView *overlay=[[[LotsaClockView alloc] initWithFont:font] autorelease];
    NSRect frame=overlay.frame;
    frame.origin=NSMakePoint(NSMaxX(self.bounds)-frame.size.width,
                             NSMaxY(self.bounds)-frame.size.height);
    overlay.frame=frame;
    overlay.autoresizingMask=NSViewMinXMargin|NSViewMinYMargin;
    overlay.wantsLayer=YES;
    [self addSubview:overlay positioned:NSWindowAbove relativeTo:nil];
    clockView=overlay;

    __block time_t minute=time(NULL)/60;
    clockTimer=[NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer) {
        time_t now=time(NULL)/60;
        if(now==minute) return;
        minute=now;
        [overlay setNeedsDisplay:YES];
    }];
}

-(void)stopAnimation
{
    [self removeClock];
    [super stopAnimation];
}

-(void)startAnimationWithDefaults:(ScreenSaverDefaults *)defaults
{
}

-(BOOL)hasConfigureSheet
{
	return configname?YES:NO;
}

-(NSWindow *)configureSheet
{
	if(!configwindow)
	{
		NSNib *nib=[[[NSNib alloc] initWithNibNamed:configname bundle:[NSBundle bundleForClass:[self class]]] autorelease];
		[nib instantiateNibWithOwner:self topLevelObjects:nil];
	}

	ScreenSaverDefaults *defaults=[self defaults];
	[self updateConfigWindow:configwindow usingDefaults:defaults];
	[clockpopup selectItemAtIndex:[[self defaults] integerForKey:@"clockSize"]];

	return configwindow;
}



-(void)setSaverName:(NSString *)name andDefaults:(NSDictionary *)defdic
{
	[savername autorelease];
	savername=[name retain];
	[self setSaverDefaults:defdic];
}

-(void)setSaverDefaults:(NSDictionary *)defdic
{
	[[self defaults] registerDefaults:defdic];
}

-(void)setConfigName:(NSString *)name
{
	[configname autorelease];
	configname=[name retain];
}

-(ScreenSaverDefaults *)defaults
{
	if(savername) return [ScreenSaverDefaults defaultsForModuleWithName:savername];
	return [ScreenSaverDefaults defaultsForModuleWithName:[[NSBundle bundleForClass:[self class]] bundleIdentifier]];
}

-(void)updateConfigWindow:(NSWindow *)window usingDefaults:(ScreenSaverDefaults *)defaults
{
}

-(void)updateDefaults:(ScreenSaverDefaults *)defaults usingConfigWindow:(NSWindow *)window
{
}

-(IBAction)configOk:(id)sender
{
	ScreenSaverDefaults *defaults=[self defaults];

	[self updateDefaults:defaults usingConfigWindow:configwindow];
	if(clockpopup) [defaults setInteger:[clockpopup indexOfSelectedItem] forKey:@"clockSize"];

	[defaults synchronize];

	[[NSApplication sharedApplication] endSheet:configwindow];
}

-(IBAction)configCancel:(id)sender
{
	[[NSApplication sharedApplication] endSheet:configwindow];
}

-(IBAction)configDefaults:(id)sender
{
	ScreenSaverDefaults *defaults=[self defaults];

	NSEnumerator *enumerator=[[defaults dictionaryRepresentation] keyEnumerator];
	NSString *key;
	while((key=[enumerator nextObject])) [defaults removeObjectForKey:key];

	[self updateConfigWindow:configwindow usingDefaults:defaults];
	[clockpopup selectItemAtIndex:[[self defaults] integerForKey:@"clockSize"]];

	[defaults synchronize];
}



-(NSOpenGLView *)view { return view; }

-(NSOpenGLContext *)openGLContext { return [view openGLContext]; }

-(BOOL)isPreview { return ispreview; }



-(double)absoluteTime
{
	struct timeval tv;
	gettimeofday(&tv,0);
	return (double)tv.tv_sec+((double)tv.tv_usec)/1000000.0;
}

-(double)time
{
	if(!starttime)
	{
		starttime=[self absoluteTime];
		return 0;
	}
	else return [self absoluteTime]-starttime;
}

-(double)deltaTime
{
	if(!prevtime)
	{
		prevtime=[self absoluteTime];
		return 0;
	}
	else
	{
		double time=[self absoluteTime];
		double dt=time-prevtime;
		prevtime=time;
		if(dt>0.1) dt=0.1;
		return dt;
	}
}




-(NSOpenGLPixelFormatAttribute)getScreenMaskForFrame:(NSRect)frame
{
	CGDirectDisplayID dispid;
	NSScreen *screen;
	NSEnumerator *enumerator=[[NSScreen screens] objectEnumerator];

	while((screen=[enumerator nextObject]))
	{
		if(!NSIsEmptyRect(NSIntersectionRect([screen frame],frame))) break;
	}

	if(screen) dispid=(CGDirectDisplayID)[[[screen deviceDescription] objectForKey:@"NSScreenNumber"] unsignedIntValue];
	else dispid=CGMainDisplayID();

	return CGDisplayIDToOpenGLDisplayMask(dispid);
}

-(NSBitmapImageRep *)captureDesktop
{
	if(!CGPreflightScreenCaptureAccess() || ![[self window] screen]) return nil;
	NSInteger windowid=[[self window] windowNumber];
	NSRect bounds=[[[self window] screen] frame];

	// Mavericks workaround: If the second window is loginwindow, use it as the base instead,
	// because it would otherwise block the view.
	NSArray *windows=[(id)CGWindowListCopyWindowInfo(kCGWindowListOptionAll,kCGNullWindowID) autorelease];
	if([windows count]>2)
	{
		NSDictionary *second=[windows objectAtIndex:1];
		NSString *owner=[second objectForKey:(NSString *)kCGWindowOwnerName];
		if([owner isEqual:@"loginwindow"])
		{
			windowid=[[second objectForKey:(NSString *)kCGWindowNumber] integerValue];
		}
	}

	// Geez Lousie, isn't there a sane way to convert these coordinate systems?
	NSRect mainscreen=[[NSScreen mainScreen] frame];
	NSEnumerator *enumerator=[[NSScreen screens] objectEnumerator];
	NSScreen *screen;
	while((screen=[enumerator nextObject]))
	{
		NSRect frame=[screen frame];
		if(frame.origin.x==0&&frame.origin.y==0) mainscreen=frame;
	}

	bounds.origin.y=-bounds.origin.y-bounds.size.height+mainscreen.size.height;

	CGImageRef image=CGWindowListCreateImage(NSRectToCGRect(bounds),
	kCGWindowListOptionOnScreenBelowWindow,
	windowid,kCGWindowImageBoundsIgnoreFraming);
    
	if(!image) return nil;
	NSBitmapImageRep *rep=[[[NSBitmapImageRep alloc] initWithCGImage:image] autorelease];
	CGImageRelease(image);
    
	return rep;
}

-(NSBitmapImageRep *)grabScreenShot
{
    NSBitmapImageRep *capture=[self captureDesktop];
    if(capture) return capture;

    NSScreen *screen=[[self window] screen] ?: [NSScreen mainScreen];
    NSURL *wallpaper=screen ? [[NSWorkspace sharedWorkspace] desktopImageURLForScreen:screen] : nil;
    NSData *data=wallpaper.isFileURL ? [NSData dataWithContentsOfURL:wallpaper] : nil;
    NSBitmapImageRep *rep=data ? [NSBitmapImageRep imageRepWithData:data] : nil;
    if(rep) return rep;

    // Retain a visible water surface even if macOS withholds both images.
    NSSize size=NSMakeSize(MAX(screen_w,1),MAX(screen_h,1));
    NSImage *background=[[[NSImage alloc] initWithSize:size] autorelease];
    [background lockFocus];
    NSGradient *gradient=[[[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithSRGBRed:0.06 green:0.12 blue:0.18 alpha:1]
        endingColor:[NSColor colorWithSRGBRed:0.20 green:0.36 blue:0.43 alpha:1]] autorelease];
    [gradient drawInRect:NSMakeRect(0,0,size.width,size.height) angle:45];
    [background unlockFocus];
    return [NSBitmapImageRep imageRepWithData:[background TIFFRepresentation]];
}

-(NSBitmapImageRep *)imageRepFromBundle:(NSString *)name
{
	NSBundle *bundle=[NSBundle bundleForClass:[self class]];
	NSString *path=[bundle pathForResource:name ofType:nil];
	return [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:path]];
}

@end




@implementation LotsaClockView

-(id)initWithFont:(NSFont *)f
{
	stroke=[f pointSize]/6;

	NSSize size=[[self pathFromString:@"88:88" atPoint:NSMakePoint(stroke,stroke) font:f] bounds].size;
	NSRect rect=NSMakeRect(0,0,size.width+2*stroke,size.height+2*stroke);

	if((self=[super initWithFrame:rect]))
	{
		font=[f retain];
	}
	return self;
}

-(void)dealloc
{
	[font release];
	[super dealloc];
}

-(void)drawRect:(NSRect)rect
{
	NSString *str=[[NSDate date] descriptionWithCalendarFormat:@"%H:%M" timeZone:nil locale:nil];
	NSBezierPath *path=[self pathFromString:str atPoint:NSMakePoint(stroke,stroke) font:font];
	[path setLineWidth:stroke];
	[path setMiterLimit:stroke/4];

//	[[NSColor redColor] set]; [NSBezierPath fillRect:[[self contentView] bounds]];
	[[NSColor blackColor] set]; [path stroke];
	[[NSColor whiteColor] set]; [path fill];
}

-(NSBezierPath *)pathFromString:(NSString *)str atPoint:(NSPoint)point font:(NSFont *)f
{
	NSTextView *textview=[[NSTextView alloc] init];
	[textview setString:str];
	[textview setFont:f];

	NSLayoutManager *layoutManager=[textview layoutManager];
	NSRange range=[layoutManager glyphRangeForCharacterRange:NSMakeRange(0,[str length]) actualCharacterRange:NULL];
	NSGlyph *glyphs=(NSGlyph *)malloc(sizeof(NSGlyph)*range.length*2);
	[layoutManager getGlyphs:glyphs range:range];

	NSBezierPath *path=[NSBezierPath bezierPath];
	[path moveToPoint:point];
	[path appendBezierPathWithGlyphs:glyphs count:range.length inFont:f];

	free(glyphs);
	[textview release];

	return path;
}

@end
