#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work="$PWD/build/metal-source"
bundle="$PWD/build/LotsaWater Metal.saver"
if [[ "${1:-}" == --release ]]; then
    bundle="$PWD/build/LotsaWater - DeQ Version.saver"
fi
mkdir -p "$work" "$bundle/Contents/"{MacOS,Resources}
python3 - "$work" <<'PY'
from pathlib import Path
import sys
out=Path(sys.argv[1])
header=Path("port/LotsaWaterView.h").read_text().replace("GLuint backtex,refltex;", "id metal;\n\tfloat metalScaleX,metalScaleY;")
(out/"LotsaWaterView.h").write_text(header)
source=Path("port/LotsaWaterView.m").read_text()
source=source.replace('SeedRandom(time(0));', 'SeedRandom(getenv("LOTSA_REFERENCE") ? 12345 : time(0));')
source=source.replace('double dt=[self deltaTime];', 'double dt=getenv("LOTSA_REFERENCE") ? 1.0/60 : [self deltaTime];')
source=source.replace('-(void)animateOneFrame\n{', '-(void)animateOneFrame\n{\n    if(!getenv("LOTSA_REFERENCE")) [self referenceStep];\n}\n\n-(void)referenceStep\n{')
(out/"reference").mkdir(exist_ok=True)
(out/"reference"/"ReferenceGL.m").write_text(source)

source='#import "Renderer.h"\n'+source.replace('isPreview:preview useGL:YES','isPreview:preview useGL:NO')
draw_start=source.index('-(void)drawRect:')
draw_end=source.index('-(void)startAnimation',draw_start)
source=source[:draw_start]+'''-(void)drawRect:(NSRect)rect
{
    // Do not expose the unscaled AppKit snapshot while Metal starts up.
    [[NSColor blackColor] setFill];
    NSRectFill(rect);
}

'''+source[draw_end:]

source=source.replace('\t[[self openGLContext] makeCurrentContext];\n','')
start=source.index('    if(rep)\n')
end=source.index('    tex_w=',start)
source=source[:start]+'''    if(!rep)
    {
        if(!screenshot) screenshot=[[self grabScreenShot] retain];
        rep=screenshot;
    }
'''+source[end:]
source=source.replace('\trefltex=[GLConverter texture2DFromRep:[self imageRepFromBundle:@"reflections.png"]];','''    NSURL *shaderURL=[[NSBundle bundleForClass:[self class]] URLForResource:@"Water" withExtension:@"metal"];
    NSString *shader=[NSString stringWithContentsOfURL:shaderURL encoding:NSUTF8StringEncoding error:NULL];
    metal=[[LWMetalRenderer alloc] initWithParent:self background:rep
        reflection:[self imageRepFromBundle:@"reflections.png"] shader:shader columns:gridsize rows:gridsize];
    if(!metal) return;
    metalScaleX=1/screen_fw;
    metalScaleY=1/screen_fh;''')
start=source.index('\tglClearColor')
end=source.index('\twaterReady=YES;',start)
source=source[:start]+source[end:]
source=source.replace('\tglDeleteTextures(1,&backtex);\n\tglDeleteTextures(1,&refltex);','\t[metal finish];\n\t[metal release];\n\tmetal=nil;')
start=source.index('\tglClear(GL_COLOR_BUFFER_BIT);')
end=source.index('\n}',start)
source=source[:start]+'''    [metal drawPositions:vert uv:tex colors:col normals:wet.n scaleX:metalScaleX
        scaleY:metalScaleY waterWidth:water_w waterHeight:water_h];'''+source[end:]
(out/"LotsaWaterView.m").write_text(source)
water=Path("port/Water.c").read_text()
# Store each mode contiguously across columns in the Metal build only.
water=water.replace("for(int x=0;x<w;x++)\n\tfor(int p=0;p<max_p;p++)","for(int p=0;p<max_p;p++)\n\tfor(int x=0;x<w;x++)")
start=water.index("\n\ti=0;",water.index("self->ampl[i]=self->state"))
end=water.index("\n/*\ti=0;",start)
replacement=Path("experiments/metal/SurfaceLoop.inc").read_text()
(out/"Water.metal.c").write_text(water[:start]+replacement+water[end:])
PY
xcrun clang -arch arm64 -mmacosx-version-min=13.0 -O2 -DClassNamePrefix=LW -DGL_SILENCE_DEPRECATION \
 -Wno-deprecated-declarations -I port -I experiments/metal -include port/LotsaWater_Prefix.pch \
 -bundle "$work/LotsaWaterView.m" experiments/metal/Renderer.m "$work/Water.metal.c" port/LotsaCore/{LotsaView.m,GLConverter.m,Random.c} \
 port/GLObject/Vector/{Matrix.c,Quaternion.c,Vector.c} \
 -framework Cocoa -framework ScreenSaver -framework OpenGL -framework Quartz -framework Metal -framework MetalKit \
 -o "$bundle/Contents/MacOS/LotsaWater"
cp port/Info.plist "$bundle/Contents/Info.plist"
if [[ "${1:-}" == --release ]]; then
    info="$bundle/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string com.deq.lotsawater "$info"
    for key in CFBundleName CFBundleDisplayName; do
        plutil -replace "$key" -string "LotsaWater - DeQ Version" "$info"
    done
    for key in CFBundleShortVersionString CFBundleVersion; do
        plutil -replace "$key" -string 1.8.11 "$info"
    done
else
    plutil -replace CFBundleIdentifier -string com.deq.lotsawater.metalprototype "$bundle/Contents/Info.plist"
fi
cp -R port/{English.lproj,Japanese.lproj,reflections.png} experiments/metal/Water.metal "$bundle/Contents/Resources/"
if [[ "${1:-}" == --release ]]; then
    for strings in "$bundle"/Contents/Resources/*.lproj/InfoPlist.strings; do
        plutil -convert xml1 "$strings"
        plutil -replace CFBundleName -string 'LotsaWater - DeQ Version' "$strings"
    done
fi
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
if [[ "${1:-}" == --release ]]; then exit 0; fi
reference="$PWD/build/LotsaWater Reference GL.saver"
mkdir -p "$reference/Contents/"{MacOS,Resources}
xcrun clang -arch arm64 -mmacosx-version-min=13.0 -O2 -DClassNamePrefix=LW -DGL_SILENCE_DEPRECATION \
 -Wno-deprecated-declarations -I port -include port/LotsaWater_Prefix.pch \
 -bundle "$work/reference/ReferenceGL.m" port/Water.c port/LotsaCore/{LotsaView.m,GLConverter.m,Random.c} \
 port/GLObject/Vector/{Matrix.c,Quaternion.c,Vector.c} \
 -framework Cocoa -framework ScreenSaver -framework OpenGL -framework Quartz \
 -o "$reference/Contents/MacOS/LotsaWater"
cp port/Info.plist "$reference/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string com.deq.lotsawater.referencegl "$reference/Contents/Info.plist"
cp -R port/{English.lproj,Japanese.lproj,reflections.png} "$reference/Contents/Resources/"
codesign --force --sign - "$reference"
