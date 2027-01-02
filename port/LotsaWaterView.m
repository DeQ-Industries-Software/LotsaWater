#import "LotsaWaterView.h"
#import "LotsaCore/GLConverter.h"
#import "LotsaCore/Random.h"



@implementation LotsaWaterView

-(id)initWithFrame:(NSRect)frame isPreview:(BOOL)preview
{
	if((self=[super initWithFrame:frame isPreview:preview useGL:YES]))
	{
		screenshot=nil;

		[self setAnimationTimeInterval:1/60.0];
		[self setConfigName:@"ConfigSheet"];
		[self setSaverName:@"com.deq.lotsawater" andDefaults:[NSDictionary dictionaryWithObjectsAndKeys:
			@"2",@"detail",
			@"1",@"accuracy",
			@"0",@"slowMotion",
			@"0.5",@"rainFall",
			@"0.5",@"depth",
			@"0",@"imageSource",
			@"",@"imageFileName",
			@"1",@"imageFade",
			@"0",@"clockSize",
		nil]];

		    }

    return self;
}

-(void)dealloc
{
	[screenshot release];
	[super dealloc];
}

-(void)drawRect:(NSRect)rect
{
	if(!screenshot)
	if([[self defaults] integerForKey:@"imageSource"]==0)
	{
		screenshot=[[self grabScreenShot] retain];
	}
	[screenshot drawAtPoint:NSMakePoint(0,0)];
}

-(void)startAnimation
{
    if(!waterReady) [super startAnimation];
}

-(void)startAnimationWithDefaults:(ScreenSaverDefaults *)defaults
{
	if(!screenshot)
	if([[self defaults] integerForKey:@"imageSource"]==0)
	{
		screenshot=[[self grabScreenShot] retain];
	}

	SeedRandom(time(0));

	int gridsize,max_p;

	switch([defaults integerForKey:@"detail"])
	{
		default: gridsize=24; break;
		case 1: gridsize=32; break;
		case 2: gridsize=48; break;
		case 3: gridsize=64; break;
		case 4: gridsize=96; break;
		case 5: gridsize=128; break;
	}

	switch([defaults integerForKey:@"accuracy"])
	{
		default: max_p=12; break;
		case 1: max_p=16; break;
		case 2: max_p=24; break;
		case 3: max_p=32; break;
		case 4: max_p=64; break;
	}

	double slow=[defaults floatForKey:@"slowMotion"];
	double rain=[defaults floatForKey:@"rainFall"];
	double d=[defaults floatForKey:@"depth"];

	t=0;
	t_next=1;
	t_div=(slow+1)*(slow+1);

	raintime=4*0.9*(rain-1)*(rain-1)+0.1;
	waterdepth=0.2+d*d*4*1.8;

	int srcid=[defaults integerForKey:@"imageSource"];
	NSString *imagename=[defaults stringForKey:@"imageFileName"];

	[[self openGLContext] makeCurrentContext];

    NSData *imageData=srcid==1 && imagename.length ? [NSData dataWithContentsOfFile:imagename] : nil;
    NSBitmapImageRep *rep=imageData ? [NSBitmapImageRep imageRepWithData:imageData] : nil;
    if(rep)
    {
        backtex=[GLConverter textureRectangleFromRep:rep];
    }
    else
    {
        if(!screenshot) screenshot=[[self grabScreenShot] retain];
        rep=screenshot;
        backtex=[GLConverter textureRectangleFromRep:rep];
    }
    tex_w=[rep pixelsWide];
    tex_h=[rep pixelsHigh];

	float screen_scale=1.3/sqrtf((float)(screen_w*screen_w+screen_h*screen_h));
	float screen_fw=(float)screen_w*screen_scale;
	float screen_fh=(float)screen_h*screen_scale;

	// Cover the viewport, preserving the image aspect ratio.
	if(screen_fw/screen_fh>(float)tex_w/(float)tex_h)
	{
		water_w=screen_fw;
		water_h=screen_fw*(float)tex_h/(float)tex_w;
	}
	else
	{
		water_w=screen_fh*(float)tex_w/(float)tex_h;
		water_h=screen_fh;
	}

	refltex=[GLConverter texture2DFromRep:[self imageRepFromBundle:@"reflections.png"]];

	InitWater(&wet,gridsize,gridsize,max_p,max_p,1,1,2*water_w,2*water_h);

/*	WaterState rnd;
	InitRandomWaterState(&rnd,&wet);
	AddWaterStateAtTime(&wet,&rnd,0);
	CleanupWaterState(&rnd);*/

	tex=malloc(wet.w*wet.h*sizeof(struct texcoord));
	col=malloc(wet.w*wet.h*sizeof(struct color));
	vert=malloc(wet.w*wet.h*sizeof(struct vertexcoord));

	int i=0;
	for(int y=0;y<wet.h;y++)
	for(int x=0;x<wet.w;x++)
	{
		float fx=(float)x/(float)(wet.w-1);
		float fy=(float)y/(float)(wet.h-1);

		vert[i].x=fx;
		vert[i].y=fy;
		col[i].a=255;

		i++;
	}

	glClearColor(0,0,0,0);
	glViewport(0,0,screen_w,screen_h);

	glActiveTextureARB(GL_TEXTURE0_ARB);
	glEnable(GL_TEXTURE_RECTANGLE_EXT);
	glBindTexture(GL_TEXTURE_RECTANGLE_EXT,backtex);
	glTexEnvf(GL_TEXTURE_ENV,GL_TEXTURE_ENV_MODE,GL_MODULATE);
	glMatrixMode(GL_TEXTURE);
	glLoadIdentity();
	glScalef((float)tex_w,(float)tex_h,1);

	glActiveTextureARB(GL_TEXTURE1_ARB);
	glEnable(GL_TEXTURE_2D);
	glBindTexture(GL_TEXTURE_2D,refltex);
	glTexEnvf(GL_TEXTURE_ENV,GL_TEXTURE_ENV_MODE,GL_ADD);
	glEnable(GL_TEXTURE_GEN_S);
	glEnable(GL_TEXTURE_GEN_T);
	glTexGeni(GL_S,GL_TEXTURE_GEN_MODE,GL_SPHERE_MAP);
	glTexGeni(GL_T,GL_TEXTURE_GEN_MODE,GL_SPHERE_MAP);
	glEnable(GL_NORMALIZE);

	glMatrixMode(GL_PROJECTION);
	glLoadIdentity();
	glScalef(1/screen_fw,1/screen_fh,-0.001);

	glMatrixMode(GL_MODELVIEW);
	glLoadIdentity();
//	glTranslatef(0,0,-5);
	glTranslatef(-water_w,water_h,-5);
	glScalef(2*water_w,-2*water_h,10);

	waterReady=YES;

	[NSOpenGLContext clearCurrentContext];
}

-(void)stopAnimation
{
	if(!waterReady) return;
	waterReady=NO;
	[[self openGLContext] makeCurrentContext];

	CleanupWater(&wet);

	glDeleteTextures(1,&backtex);
	glDeleteTextures(1,&refltex);

	free(tex);
	free(col);
	free(vert);
	[screenshot release];
	screenshot=nil;

	[NSOpenGLContext clearCurrentContext];

	[super stopAnimation];
}

-(void)animateOneFrame
{

	if(!waterReady) return;
	int i;

	[[self openGLContext] makeCurrentContext];

	double dt=[self deltaTime];
	t+=dt/t_div;

	while(t>t_next)
	{
		float x0=RandomFloat()*wet.lx;
		float y0=RandomFloat()*wet.ly;

		WaterState drip1,drip2;
		InitDripWaterState(&drip1,&wet,x0,y0,0.14,-0.01);
		InitDripWaterState(&drip2,&wet,x0,y0,0.07,0.01);
//		softdrip_state drip(0.5*wet->lx,0.5*wet->ly,wet);
		AddWaterStateAtTime(&wet,&drip1,t_next);
		AddWaterStateAtTime(&wet,&drip2,t_next);
		CleanupWaterState(&drip1);
		CleanupWaterState(&drip2);

//		t_next+=0.3;
		t_next+=(5-raintime)*exp(-t_next/10)+raintime;
	}

	CalculateWaterSurfaceAtTime(&wet,t);

	float fade=[[self defaults] floatForKey:@"imageFade"];
	if(![self isPreview]&&t<1) fade=1-(1-fade)*(t*t*(3-2*t));

	// Keep the float-only refraction loop separate from byte color packing.
	const int count=wet.w*wet.h;
	const vec3_t *restrict normals=wet.n;
	const float *restrict heights=wet.z;
	const struct vertexcoord *restrict vertices=vert;
	struct texcoord *restrict uv=tex;
	for(i=0;i<count;i++)
	{
		float dx=normals[i].x, dy=normals[i].y;
		float r2=dx*dx+dy*dy;
		// The height field always has a unit Z component.
		float cos_a=1.0f/sqrtf(r2+1.0f);
		float sin2=1.0f-cos_a*cos_a;
		float sin_a=sqrtf(sin2>0 ? sin2 : 0);
		float sin_b=sin_a/1.333f;
		float sin_ab=sin_a*sqrtf(1.0f-sin_b*sin_b)-cos_a*sin_b;
		float r=sqrtf(r2);
		float radius=r>0.000001f ? r : 1.0f;
		float bend=r>0.000001f ? sin_ab : 0.0f;
		float d=heights[i]+waterdepth;
		uv[i].u=vertices[i].x-dx/radius*bend*d/water_w;
		uv[i].v=vertices[i].y-dy/radius*bend*d/water_h;
	}
	for(i=0;i<count;i++)
	{
		float c=-(normals[i].x+normals[i].y)*3.0f+1.0f;
		if(c<0.0f) c=0.0f;
		if(c>1.0f) c=1.0f;
		col[i].r=col[i].g=col[i].b=(int)(c*fade*255.0f);
	}

	glClear(GL_COLOR_BUFFER_BIT);

	glShadeModel(GL_SMOOTH);
	glDisable(GL_BLEND);

	glTexCoordPointer(2,GL_FLOAT,sizeof(struct texcoord),tex);
	glColorPointer(4,GL_UNSIGNED_BYTE,4,col);
	glNormalPointer(GL_FLOAT,sizeof(vec3_t),wet.n); 
	glVertexPointer(2,GL_FLOAT,sizeof(struct vertexcoord),vert); 

	glEnableClientState(GL_TEXTURE_COORD_ARRAY);
	glEnableClientState(GL_COLOR_ARRAY);
	glEnableClientState(GL_NORMAL_ARRAY);
	glEnableClientState(GL_VERTEX_ARRAY);


	i=0;
	for(int y=0;y<wet.h-1;y++)
	{
		glBegin(GL_TRIANGLE_STRIP);
		for(int x=0;x<wet.w;x++)
		{
			glArrayElement(i);
			glArrayElement(i+wet.w);
			i++;
		}
		glEnd();
	}


	[[self openGLContext] flushBuffer];

	[NSOpenGLContext clearCurrentContext];
}

-(NSWindow *)configureSheet
{
    BOOL firstLoad=configwindow==nil;
    NSWindow *sheet=[super configureSheet];
    if(!sheet || !firstLoad) return sheet;

    NSView *original=[[[sheet contentView] retain] autorelease];
    NSSize size=original.frame.size;
    const CGFloat headerHeight=25;
    [sheet setContentSize:NSMakeSize(size.width,size.height+headerHeight)];
    NSView *container=[[[NSView alloc] initWithFrame:
        NSMakeRect(0,0,size.width,size.height+headerHeight)] autorelease];
    sheet.contentView=container;
    original.frame=NSMakeRect(0,0,size.width,size.height);
    [container addSubview:original];

    NSTextField *credit=[NSTextField labelWithString:@"DeQuevedo version"];
    credit.frame=NSMakeRect(0,size.height+2,size.width,19);
    credit.alignment=NSTextAlignmentCenter;
    credit.textColor=NSColor.secondaryLabelColor;
    [container addSubview:credit];

    NSRect imageWellFrame=imageview.frame;
    NSView *options=imageview.superview;
    [imageview setHidden:YES];
    chooseImageButton=[NSButton buttonWithTitle:@"Choose Image…" target:self action:@selector(chooseImage:)];
    chooseImageButton.bezelStyle=NSBezelStyleRounded;
    NSRect buttonFrame=NSMakeRect(NSMinX(imageWellFrame),NSMaxY(imageWellFrame)-28,
                                  NSWidth(imageWellFrame),28);
    chooseImageButton.frame=buttonFrame;
    [options addSubview:chooseImageButton];

    // Move the existing clock row up without rebuilding the localized sheet.
    if(clockpopup.superview==options)
    {
        NSRect clockFrame=clockpopup.frame;
        CGFloat delta=NSMinY(buttonFrame)-NSMaxY(clockFrame)-15;
        if(delta>0)
        {
            for(NSView *control in options.subviews)
            {
                if(![control isKindOfClass:NSTextField.class]) continue;
                NSRect label=control.frame;
                if(NSMinX(label)<NSMinX(imageWellFrame)-8 || NSMaxX(label)>NSMinX(clockFrame)+4 ||
                   fabs(NSMidY(label)-NSMidY(clockFrame))>8) continue;
                label.origin.y+=delta;
                control.frame=label;
                break;
            }
            clockFrame.origin.y+=delta;
            clockpopup.frame=clockFrame;
        }
    }

    [self pickImageSource:imgsrc];
    return sheet;
}

-(void)updateConfigWindow:(NSWindow *)window usingDefaults:(ScreenSaverDefaults *)defaults
{
	[detail setIntValue:[defaults integerForKey:@"detail"]];
	[accuracy setIntValue:[defaults integerForKey:@"accuracy"]];
	[slomo setFloatValue:[defaults floatForKey:@"slowMotion"]];
	[rainfall setFloatValue:[defaults floatForKey:@"rainFall"]];
	[depth setFloatValue:[defaults floatForKey:@"depth"]];
	[imagefade setFloatValue:[defaults floatForKey:@"imageFade"]];
	[imgsrc selectItemAtIndex:[defaults integerForKey:@"imageSource"]];
	[imageview setFileName:[defaults stringForKey:@"imageFileName"]];

	[self pickImageSource:imgsrc];
}

-(void)updateDefaults:(ScreenSaverDefaults *)defaults usingConfigWindow:(NSWindow *)window
{
	[defaults setInteger:[detail intValue] forKey:@"detail"];
	[defaults setInteger:[accuracy intValue] forKey:@"accuracy"];
	[defaults setFloat:[slomo floatValue] forKey:@"slowMotion"];
	[defaults setFloat:[rainfall floatValue] forKey:@"rainFall"];
	[defaults setFloat:[depth floatValue] forKey:@"depth"];
	[defaults setFloat:[imagefade floatValue] forKey:@"imageFade"];
	[defaults setInteger:[imgsrc indexOfSelectedItem] forKey:@"imageSource"];
	[defaults setObject:([imageview fileName] ?: @"") forKey:@"imageFileName"];
}

-(IBAction)pickImageSource:(id)sender
{
    BOOL chooseFile=[imgsrc indexOfSelectedItem]==1;
    chooseImageButton.hidden=!chooseFile;
    NSString *filename=[imageview fileName];
    chooseImageButton.toolTip=filename.length ? filename.lastPathComponent : nil;
}

-(IBAction)chooseImage:(id)sender
{
    NSOpenPanel *panel=[NSOpenPanel openPanel];
    panel.canChooseDirectories=NO;
    panel.allowsMultipleSelection=NO;
    panel.allowedFileTypes=[NSImage imageTypes];
    [panel beginSheetModalForWindow:configwindow completionHandler:^(NSModalResponse result) {
        if(result!=NSModalResponseOK) return;
        [imageview setFileName:panel.URL.path];
        [self pickImageSource:imgsrc];
    }];
}

-(IBAction)dropImage:(id)sender
{
	[imgsrc selectItemAtIndex:1];
	[self pickImageSource:imgsrc];
}



+(BOOL)performGammaFade
{
    return NO;
}

@end



@implementation ImagePicker

-(id)initWithCoder:(NSCoder *)coder
{
	if((self=[super initWithCoder:coder]))
	{
		filename=nil;
	}
	return self;
}

-(void)dealloc
{
	[filename release];
	[super dealloc];
}

-(void)concludeDragOperation:(id <NSDraggingInfo>)sender
{
	NSPasteboard *pboard=[sender draggingPasteboard];
	NSString *type=[pboard availableTypeFromArray:[NSArray arrayWithObjects:
	NSFilenamesPboardType,NSTIFFPboardType,NSPICTPboardType,nil]];


	if(type==NSFilenamesPboardType)
	{
		[self setFileName:[[pboard propertyListForType:NSFilenamesPboardType] objectAtIndex:0]];
	}
	else
	{
		NSFileManager *fm=[NSFileManager defaultManager];
		NSString *path=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) objectAtIndex:0];
		NSString *dir=[path stringByAppendingPathComponent:@"LotsaBlankers"];
		if(![fm fileExistsAtPath:dir]) [fm createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:nil error:NULL];

		NSString *ext=type==NSTIFFPboardType?@"tiff":@"pict";
		NSString *imagename=[[dir stringByAppendingPathComponent:@"LotsaWater"] stringByAppendingPathExtension:ext];
		[[pboard dataForType:type] writeToFile:imagename atomically:NO];

		[self setFileName:imagename];
	}

    [super concludeDragOperation:sender];
}

-(void)setFileName:(NSString *)newname
{
	[filename autorelease];
	filename=[newname retain];
}

-(NSString *)fileName { return filename; }

@end

/*			NSUserDefaults *desktopdefs=[[NSUserDefaults alloc] init];
			[desktopdefs addSuiteNamed:@"com.apple.desktop"];
			NSString *desktopname=[[[desktopdefs objectForKey:@"Background"] objectForKey:@"default"] objectForKey:@"ImageFilePath"];
			[desktopdefs release];*/
