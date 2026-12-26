# Star Trek: Voyager helper functions by http://twitter.com/renzumusic | 2023-2024
# These functions were designed for a specific project, not general use per se,
# so they're not terribly robust or well documented.

Function ContrastMap(clip input, string "Format", bool "LtoF", int "CropSides", int "PreMedianBlur", float "Blur1", float "Blur2", bool "UseMedianBlur", float "PreGamma", float "PreScale", bool "PostScale", float "Scoop", float "Amp", float "PostAmp", bool "Internal12Bit")
{
Format = Default(Format, "Y10")
LtoF = Default(LtoF, True)
CropSides = Default(CropSides, 11)
PreMedianBlur = Default(PreMedianBlur, 0)
Blur1 = Default(Blur1, 0.0)
Blur2 = Default(Blur2, 1.0)
UseMedianBlur = Default(UseMedianBlur, True)
PreGamma = Default(PreGamma, 1.0)
PreScale = Default(PreScale, 1)
PostScale = Default(PostScale, True) #After prescale, restore original res.
Scoop = Default(Scoop, 0).Max(0)
Amp = Default(Amp, 1.0).Max(0)
PostAmp = Default(PostAmp, 1.0).Max(0)
Internal12Bit = Default(Internal12Bit, False)
ResX = input.Width
ResY = input.Height
BitsMax = Internal12Bit ? 4095 : 1023

input = Format != "" ? LtoF ? input.z_ConvertFormat(pixel_type="Y10", colorspace_op="unspec:unspec:unspec:l=>unspec:unspec:unspec:f") : input.z_ConvertFormat(pixel_type="Y10") : LtoF ? input.z_ConvertFormat(colorspace_op="unspec:unspec:unspec:l=>unspec:unspec:unspec:f") : input

input = Internal12Bit ? input.ConvertBits(12) : input

input = PreMedianBlur > 0 ? input.MedianBlur(radiusy=PreMedianBlur) : input

InputA = PreGamma != 1.0 ? input.Levels(0,PreGamma,BitsMax,0,BitsMax, Coring=False) : input
InputB = PreGamma != 1.0 ? input.Levels(0,PreGamma,BitsMax,0,BitsMax, Coring=False) : input

InputA = PreScale != 1 ? InputA.SmartResize(Round(ResX * PreScale), Round(ResY * PreScale)) : InputA
InputB = PreScale != 1 ? InputB.SmartResize(Round(ResX * PreScale), Round(ResY * PreScale)) : InputB

InputA = Blur1 > 0 ? UseMedianBlur ? InputA.MedianBlur(radiusy=Round(Blur1)) : InputA.FastBlur(Blur1, Gamma=False) : InputA
InputB = Blur2 > 0 ? UseMedianBlur ? InputB.MedianBlur(radiusy=Round(Blur2)) : InputB.FastBlur(Blur2, Gamma=False) : InputB

Math = String("x 128 - abs "+String(Round(16 * Amp))+" *")
Map = mt_lut(mt_makediff(InputA, InputB), Math, scale_inputs="intf").Limiter(min_luma=0, max_luma=BitsMax).ToMask()

Map = PreScale != 1 && PostScale ? Map.Spline64Resize(ResX, ResY) : Map

Map = (PostAmp != 1 || Scoop > 0) ? Map.Levels(Round(BitsMax * Scoop),1,Round((1023 / PostAmp).Min(1023)),0,Round(Min((1023 * PostAmp), 1023)), Coring=False) : Map

Map = Internal12Bit ? Map.ConvertBits(10) : Map

Map = CropSides > 0 ? Map.Crop(CropSides, 0, 0 - CropSides, 0).AddBorders(CropSides,0,CropSides,0, color_yuv=$008080) : Map

Return(Map)}


Function EdgeMap(clip input, int "CropSides", float "Chroma", string "Mode", float "PreGamma", float "PreScale", bool "PostScale", float "Scoop",float "Amp", bool "DebugChroma")
{
CropSides = Default(CropSides, 11)
Chroma = Default(Chroma, 0.0) #Float 0-1 chroma influence
Mode = Default(Mode, "prewitt")
PreGamma = Default(PreGamma, 1)
PreScale = Default(PreScale, 1)
PostScale = Default(PostScale, True) #After prescale, restore original res.
Scoop = Default(Scoop, 0).Max(0)
Amp = Default(Amp, 1.0).Max(0)
ResX = input.Width
ResY = input.Height
DoChroma = Chroma > 0 ? 3 : 1
DebugChroma = Default(DebugChroma, False)

input = input.z_ConvertFormat(pixel_type="YUV444P10")

WorkingInput = PreGamma != 1 ? input.Levels(0,PreGamma,1023,0,1023, Coring=False) : input
WorkingInput = PreScale != 1 ? WorkingInput.SmartResize(Round(ResX * PreScale),Round(ResY * PreScale)) : WorkingInput

EdgeBase = WorkingInput.mt_edge(thY1=0, thY2=255, thC1=0, thC2=255, Mode=Mode, Y=3,U=DoChroma,V=DoChroma)
EdgeUV = OverlayAdd(EdgeBase.UtoY.ToMask(), EdgeBase.VtoY.ToMask()).levels(0,1,(1023 / Max(Chroma, 1)),0,1023, Coring=False)

Edgy = Chroma > 0 ? OverlayLighten(EdgeBase.ToMask(), EdgeUV, Opacity=Min(Chroma,1)) : EdgeBase.ToMask()

Edgy = PreScale != 1 && PostScale ? Edgy.SmartResize(ResX, ResY) : Edgy

Edgy = (Amp != 1 || Scoop > 0) ? Edgy.Levels(Round(1023 * Scoop),1,Round((1023 / Amp).Min(1023)),0,Round(Min((1023 * Amp), 1023)), Coring=False) : Edgy

Edgy = CropSides > 0 ? Edgy.Crop(CropSides, 0, 0 - CropSides, 0).AddBorders(CropSides,0,CropSides,0, color_yuv=$008080) : Edgy

Edgy = Chroma > 0 ? DebugChroma ? StackHorizontal(EdgeBase.ToMask().Text(" Y edges"), EdgeUV.Text(" UV edges")) : Edgy : Edgy

Return(Edgy)}


Function FlipFlop(clip input, clip input2, int "CycleDuration") #Debug; flips between two video inputs
{CycleDuration = Default(CycleDuration, 2)
Condition = String("current_frame % "+String(CycleDuration))
Comparison = String((CycleDuration / 2))
Output = ConditionalFilter(input, input, input2, Condition, "<", Comparison)
Return(Output)}

Function FlipFlipFlop(clip input, clip input2, clip input3) #Debug, alternates between three video inputs
{WorkingClip = ConditionalFilter(input, input, input2, "current_frame % 3", "=", "1")
WorkingClip = ConditionalFilter(input, WorkingClip, input3, "current_frame % 3", ">", "0")
Return(WorkingClip)}


Function Grow(clip input, int "Radius", bool "Chroma") #Easy mask expand; idk how to loop lul
{
Radius = Default(Radius, 1)
Chroma = Default(Chroma, False)
CI = Chroma ? 3 : 1

WorkingClip = input.mt_expand(U=CI,V=CI)
WorkingClip = Radius > 9 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 9 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 8 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 7 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 6 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 5 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 4 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 3 ? WorkingClip.mt_expand(U=CI,V=CI).mt_expand(U=CI,V=CI) : WorkingClip
WorkingClip = Radius == 2 ? WorkingClip.mt_expand(U=CI,V=CI) : WorkingClip

Return(WorkingClip)}

Function SoftGrow(clip input, int "Radius") #idk how to loop lul
{
Radius = Default(Radius, 1)

Grow1 = input.mt_expand()
Grow2 = Grow1.mt_expand()
Grow3 = Grow2.mt_expand()
Grow4 = Grow3.mt_expand()
Grow5 = Grow4.mt_expand()
Grow6 = Grow5.mt_expand()
Grow7 = Grow6.mt_expand()
Grow8 = Grow7.mt_expand()
Grow9 = Grow8.mt_expand()
GrowX = Grow9.mt_expand()

Mix1 = Input.Overlay(Grow1, Opacity=(1.0 / 2))
Mix2 = Mix1.Overlay(Grow2, Opacity=(1.0 / 3))
Mix3 = Mix2.Overlay(Grow3, Opacity=(1.0 / 4))
Mix4 = Mix3.Overlay(Grow4, Opacity=(1.0 / 5))
Mix5 = Mix4.Overlay(Grow5, Opacity=(1.0 / 6))
Mix6 = Mix5.Overlay(Grow6, Opacity=(1.0 / 7))
Mix7 = Mix6.Overlay(Grow7, Opacity=(1.0 / 8))
Mix8 = Mix7.Overlay(Grow8, Opacity=(1.0 / 9))
Mix9 = Mix8.Overlay(Grow9, Opacity=(1.0 / 10))
MixX = Mix9.Overlay(GrowX, Opacity=(1.0 / 11))

R = Radius #Alias
WorkingClip = R == 1 ? Mix1 : R == 2 ? Mix2 : R == 3 ? Mix3 : R == 4 ? Mix4 : R == 5 ? Mix5 : R == 6 ? Mix6 : R == 7 ? Mix7 : R == 8 ? Mix8 : R == 9 ? Mix9 : R > 9 ? MixX : Input

Return(WorkingClip)}

Function Shrink(clip input, int "Radius") #Easy mask inpand; idk how to loop lul
{

Radius = Default(Radius, 1)

WorkingClip = input.mt_inpand()
WorkingClip = Radius > 9 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 9 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 8 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 7 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 6 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 5 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 4 ? WorkingClip.mt_inpand().mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 3 ? WorkingClip.mt_inpand().mt_inpand() : WorkingClip
WorkingClip = Radius == 2 ? WorkingClip.mt_inpand() : WorkingClip

Return(WorkingClip)}

Function Amp(clip input, float "Amp", bool "Coring") #Easy levels but for clipping or darkening with a single knob.
{
Amp = Default(Amp, 1)
Coring = Default(Coring, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255
input.Levels(0,1,Round((Mx / Amp).Min(Mx)),0,Round(Min((Mx * Amp), Mx)), Coring=Coring)
}

Function LevelsSimple(clip input, float "LMin", float "LMax", bool "Coring") #Levels but just for clipping values
{
LMin = Default(LMin, 0.0)
LMax = Default(LMax, 1.0)
Coring = Default(Coring, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255
Return(input.Levels(Round(Mx * LMin),1,Round(Mx * LMax),0, Mx, Coring=Coring))}

Function LevelsFloat(clip input, float "ILow", float "Gamma", float "IHigh", float "OLow", float "OHigh", bool "Coring") #Full levels with 0-1 floats
{
ILow = Default(ILow, 0.0)
Gamma = Default(Gamma, 1.0)
IHigh = Default(IHigh, 1.0)
OLow = Default(OLow, 0.0)
OHigh = Default(OHigh, 1.0)
Coring = Default(Coring, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255
Return(input.Levels(Round(Mx * ILow),Gamma,Round(Mx * IHigh),Round(Mx * OLow),Round(Mx * OHigh), Coring=Coring))}

Function LevelsMinMax(clip input, float "LMin", float "LMax", bool "Coring") #Levels but just for rescaling output
{
LMin = Default(LMin, 0.0)
LMax = Default(LMax, 1.0)
Coring = Default(Coring, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255
Return(input.Levels(0,1,Mx,Round(Mx * LMin), Round(Mx * LMax), Coring=Coring))}

Function Gamma(clip input, float "Gamma", bool "Coring") #Levels but just the gamma adjustment
{
Coring = Default(Coring, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255 #Max value
Return(input.Levels(0,Gamma,Mx,0,Mx, Coring=Coring))}

Function FastBlurNG(clip input, float "Radius") #Shortcut for blurring masks
{Return(input.FastBlur(Radius, Gamma=False))}

Function Scale(clip input, float "Scale", bool "PreBlur") #Easy resize via a single float
{PreBlur = Default(PreBlur, False)
input = PreBlur ? input.Blur(1) : input
Scaled = Scale > 1 ? input.BilinearResize(Round(input.Width * Scale), Round(input.Height * Scale)) : input.Spline64Resize(Round(input.Width * Scale), Round(input.Height * Scale))
Return(Scaled)}

Function SmartResize(clip input, int ResX, int ResY) #Selects Spline64 for downscaling
{DoIt = (input.Height == ResY && input.Width == ResX) ? False : True
Rescaled = (input.Height < ResY && input.Width < ResX) ? input.BilinearResize(ResX, ResY) : input.Spline64Resize(ResX, ResY)
Return( DoIt ? Rescaled : Input )}

Function MatchSize(clip input, clip input2)
{Return(input.SmartResize(input2.Width, input2.Height))}

Function SmartLoad(string FileName, bool "Audio", Bool "Debug") #Loads a video source; adds the extension automatically
{Audio = Default(Audio, False)
DebugFailures = Default(Debug, False)
LoadThis = Exist(FileName+".mov") ? FileName+".mov" : "Fail"
LoadThis = Exist(FileName+".mp4") ? FileName+".mp4" : LoadThis
LoadThis = Exist(FileName+".mkv") ? FileName+".mkv" : LoadThis
LoadThis = Exist(FileName+".avi") ? FileName+".avi" : LoadThis

DebugFailuresClip = BlankClip(Width=1280, Height=720, length=999, pixel_type="YUV444P10", color=$000000).AssumeFPS(24).Subtitle(String("SmartLoad couldn't load "+FileName+" .mov nor .mp4"), align=5, Size=32)
WorkingClip = (DebugFailures && LoadThis == "Fail") ? DebugFailuresClip : Audio ? LSMASHVideoSource(LoadThis) : LSMASHVideoSource(LoadThis).KillAudio
Return(WorkingClip)}

Function OverlayAdd(clip input, clip input2, float "Opacity")
{Opacity = Default(Opacity, -1)
Output = Opacity > 0 ? Overlay(input, input2, Mode="Add", Opacity=Opacity) : Overlay(input, input2, Mode="Add")
Return(Output)}

Function OverlaySubtract(clip input, clip input2, float "Opacity")
{Opacity = Default(Opacity, -1)
Output = Opacity > 0 ? Overlay(input, input2, Mode="Subtract", Opacity=Opacity) : Overlay(input, input2, Mode="Subtract")
Return(Output)}

Function OverlayLighten(clip input, clip input2, float "Opacity")
{Opacity = Default(Opacity, -1)
Output = Opacity > 0 ? Overlay(input, input2, Mode="Lighten", Opacity=Opacity) : Overlay(input, input2, Mode="Lighten")
Return(Output)}

Function OverlayMultiply(clip input, clip input2, float "Opacity")
{Opacity = Default(Opacity, -1)
Output = Opacity > 0 ? Overlay(input, input2, Mode="Multiply", Opacity=Opacity) : Overlay(input, input2, Mode="Multiply")
Return(Output)}

Function OverlayDarken(clip input, clip input2, float "Opacity")
{Opacity = Default(Opacity, -1)
Output = Opacity > 0 ? Overlay(input, input2, Mode="Darken", Opacity=Opacity) : Overlay(input, input2, Mode="Darken")
Return(Output)}

Function ToMask(clip input, bool "LtoF", int "Bits", bool "Interlaced") #Easy Y-format with L to F
{LtoF = Default(LtoF, True)
Bits = Default(Bits, 10)
Interlaced = Default(Interlaced, False)
BitsString = String("Y"+String(Bits))
Output = LtoF ? input.z_ConvertFormat(pixel_type=BitsString, colorspace_op="unspec:unspec:unspec:l=>unspec:unspec:unspec:f", interlaced=Interlaced) : input.z_ConvertFormat(pixel_type=BitsString, interlaced=Interlaced)
Return(Output)}

Function FromMask(clip input, bool "FtoL", int "Bits", bool "Interlaced") #Easy formatting of Y-masks for display; with F to L
{LtoF = Default(FtoL, True)
Bits = Default(Bits, 10)
Interlaced = Default(Interlaced, False)
BitsString = String("YUV444P"+String(Bits))
Output = LtoF ? input.z_ConvertFormat(pixel_type=BitsString, colorspace_op="unspec:unspec:unspec:f=>unspec:unspec:unspec:l", interlaced=Interlaced) : input.z_ConvertFormat(pixel_type=BitsString, interlaced=Interlaced)
Return(Output)}

Function ToWorkingFormat(clip input, bool "FtoL", int "Bits") #easy YUV444
{LtoF = Default(FtoL, False)
Bits = Default(Bits, 10)
BitsString = String("YUV444P"+String(Bits))
Output = LtoF ? input.z_ConvertFormat(pixel_type=BitsString, colorspace_op="unspec:unspec:unspec:f=>unspec:unspec:unspec:l") : input.z_ConvertFormat(pixel_type=BitsString)
Return(Output)}

Function FtoL(clip input)
{Return(input.z_ConvertFormat(colorspace_op="unspec:unspec:unspec:f=>unspec:unspec:unspec:l"))}

Function LtoF(clip input)
{Return(input.z_ConvertFormat(colorspace_op="unspec:unspec:unspec:l=>unspec:unspec:unspec:f"))}

Function Future(clip input, int "Frames")
{Frames = Default(Frames, 1)
Return(input.KillAudio.trim(Frames, input.FrameCount)+BlankClip(Length=Frames, Width=input.Width, Height=input.Height, pixel_type=input.PixelType, fps=input.FrameRate, audio_rate=0))}

Function Past(clip input, int "Frames")
{Frames = Default(Frames, 1)
Return(input.trim(1,Frames)+input)}

Function Hyst(clip input, int "Shrink")
{Return(mt_hysteresis(input.Shrink(Shrink), input))}

Function DifferenceMap(clip input, clip input2, float "LMin", float "LMax", int "ResX", int "ResY", string "MathScale", bool "Bits10", bool "Chroma", bool "LtoF", bool "Interlaced") #Compares two clips at a supersampled internal resolution if specified and masks regions where difference exceeds a threshold. Outputs a Y10 mask.
{ 
LMin = Default(LMin, 0.0) #0-1 float
LMax = Default(LMax, 1.0) #0-1 float
ResX = Default(ResX, input.Width)
ResY = Default(ResY, input.Height)
Interlaced = Default(Interlaced, False)
MathScale = Default(MathScale, "intf")
Bits10 = Default(Bits10, True)
Chroma = Default(Chroma, False)
LtoF = Default(LtoF, True)

i1Y = input.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY)
i2Y = input2.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY)
i1U = Chroma ? input.UtoY.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY) : i1Y
i2U = Chroma ? input2.UtoY.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY) : i1Y
i1V = Chroma ? input.VtoY.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY) : i1Y
i2V = Chroma ? input2.VtoY.ToMask(Bits=12, LtoF=LtoF, Interlaced=Interlaced).SmartResize(ResX,ResY) : i1Y

MaskY = mt_lut(mt_makediff(i1Y, i2Y), "x 128 - abs", scale_inputs=MathScale).Levels(Round(4095 * LMin),1,Round(4095 * LMax),0,4095, Coring=False)
MaskU = mt_lut(mt_makediff(i1U, i2U), "x 128 - abs", scale_inputs=MathScale).Levels(Round(4095 * LMin),1,Round(4095 * LMax),0,4095, Coring=False)
MaskV = mt_lut(mt_makediff(i1V, i2V), "x 128 - abs", scale_inputs=MathScale).Levels(Round(4095 * LMin),1,Round(4095 * LMax),0,4095, Coring=False)
FinalDifferenceMap = Chroma ? OverlayLighten(OverlayLighten(MaskU, MaskV), MaskY) : MaskY

BitsThough = Bits10 ? 10 : 8 #DEPRECATED
Return(FinalDifferenceMap.ToMask(Bits=BitsThough, LtoF=False, Interlaced=Interlaced))
}

Function MergeTriple (clip input, clip input2, clip input3, clip LumaMask, bool "Debug") #mt_merge three clips
{Debug = Default(Debug, False)
input = Debug ? input.Grayscale().ColorYUV(off_u=20) : input
input2 = Debug ? input2.Grayscale().Colorize(False) : input2
input3 = Debug ? input3.Grayscale().Colorize(True) : input3
MergeUpper = mt_merge(input2, input3, LumaMask.LevelsSimple(0.5,1), Luma=True)
MergeLower = mt_merge(input, input2, LumaMask.LevelsSimple(0,0.5), Luma=True)
Return( mt_merge(MergeLower, MergeUpper, LumaMask.LevelsSimple(0.499,0.5), Luma=True) )}

Function Colorize (clip input, bool "Mode")
{Mode = Default(Mode, True)
Value = Mode ? 50 : -50
Return( Input.ColorYUV(off_u=Value, off_v=Value) )}

Function HalfResize (clip input)
{Return( input.Spline64Resize(Round(input.Width / 2), Round(input.Height / 2)))}

Function DoubleResize (clip input)
{Return( input.BilinearResize(Round(input.Width * 2), Round(input.Height * 2)))}

Function ResizeWidth (clip input, int "XRes")
{AR = input.Height / (input.Width * 1.0)
Return( input.SmartResize(XRes, Round(XRes * AR)) )}

Function ResizeHeight (clip input, int "YRes")
{AR = (input.Width * 1.0) / input.Height
Return( input.SmartResize(Round(YRes * AR), YRes) )}

Function CropSimple (clip input, Float "Left", Float "Top", Float "Right", Float "Bottom")
{Left = Default(Left, 0.0)
Top = Default(Top, 0.0)
Right = Default(Right, 0.0)
Bottom = Default(Bottom, 0.0)
Return( input.Crop(Round(Left), Round(Top), Round(0 - Right), Round(0 - Bottom)) )}

Function CropTo (clip input, Float "XRes", Float "YRes")
{XCrop = Round(((input.Width - XRes) / 2).Max(0))
YCrop = Round(((input.Height - YRes) / 2).Max(0))
Return( input.Crop(XCrop, YCrop, 0 - XCrop, 0 - YCrop) )}

Function MatchDuration(clip input, clip input2) #Add padding to input to match 2nd clip's frame count
{DummyDuration = input2.FrameCount - input.FrameCount
Dummy = input.BlankClip(length=DummyDuration)
Return( DummyDuration > 0 ? Input.KillAudio+Dummy.KillAudio : Input  )}

Function AddDuration(clip input, Int "Duration") #Add padding
{Dummy = BlankClip(length=Duration, Width=input.Width, Height=input.Height, pixel_type=input.PixelType)
Return( Duration > 0 ? Input.KillAudio+Dummy.KillAudio : Input  )}

Function LoopToDuration(clip input, clip input2) #Loop input to match 2nd clip's duration
{LoopQuantity = (input2.FrameCount / input.FrameCount) + 1
Looped = input.Loop(LoopQuantity)
Return( Looped.Trim(0, input2.FrameCount) )}

Function ChunkLoad(string FileName, bool "Debug") #Esoteric way to patch a long video with a shorter one
{
Debug = Default(Debug, False)
IntermediateFull = SmartLoad(FileName)
ChunkCount = (IntermediateFull.FrameCount / 2000) + 1
Running = IntermediateFull.GetChunk(Filename=FileName,ChunkNo=01,Debug=Debug)
Running = ChunkCount >= 02 ? Running+IntermediateFull.GetChunk(FileName,02,Debug=Debug) : Running
Running = ChunkCount >= 03 ? Running+IntermediateFull.GetChunk(FileName,03,Debug=Debug) : Running
Running = ChunkCount >= 04 ? Running+IntermediateFull.GetChunk(FileName,04,Debug=Debug) : Running
Running = ChunkCount >= 05 ? Running+IntermediateFull.GetChunk(FileName,05,Debug=Debug) : Running
Running = ChunkCount >= 06 ? Running+IntermediateFull.GetChunk(FileName,06,Debug=Debug) : Running
Running = ChunkCount >= 07 ? Running+IntermediateFull.GetChunk(FileName,07,Debug=Debug) : Running
Running = ChunkCount >= 08 ? Running+IntermediateFull.GetChunk(FileName,08,Debug=Debug) : Running
Running = ChunkCount >= 09 ? Running+IntermediateFull.GetChunk(FileName,09,Debug=Debug) : Running
Running = ChunkCount >= 10 ? Running+IntermediateFull.GetChunk(FileName,10,Debug=Debug) : Running
Running = ChunkCount >= 11 ? Running+IntermediateFull.GetChunk(FileName,11,Debug=Debug) : Running
Running = ChunkCount >= 12 ? Running+IntermediateFull.GetChunk(FileName,12,Debug=Debug) : Running
Running = ChunkCount >= 13 ? Running+IntermediateFull.GetChunk(FileName,13,Debug=Debug) : Running
Running = ChunkCount >= 14 ? Running+IntermediateFull.GetChunk(FileName,14,Debug=Debug) : Running
Running = ChunkCount >= 15 ? Running+IntermediateFull.GetChunk(FileName,15,Debug=Debug) : Running
Running = ChunkCount >= 16 ? Running+IntermediateFull.GetChunk(FileName,16,Debug=Debug) : Running
Running = ChunkCount >= 17 ? Running+IntermediateFull.GetChunk(FileName,17,Debug=Debug) : Running
Running = ChunkCount >= 18 ? Running+IntermediateFull.GetChunk(FileName,18,Debug=Debug) : Running
Running = ChunkCount >= 19 ? Running+IntermediateFull.GetChunk(FileName,19,Debug=Debug) : Running
Running = ChunkCount >= 20 ? Running+IntermediateFull.GetChunk(FileName,20,Debug=Debug) : Running
Running = ChunkCount >= 21 ? Running+IntermediateFull.GetChunk(FileName,21,Debug=Debug) : Running
Running = ChunkCount >= 22 ? Running+IntermediateFull.GetChunk(FileName,22,Debug=Debug) : Running
Running = ChunkCount >= 23 ? Running+IntermediateFull.GetChunk(FileName,23,Debug=Debug) : Running
Running = ChunkCount >= 24 ? Running+IntermediateFull.GetChunk(FileName,24,Debug=Debug) : Running
Running = ChunkCount >= 25 ? Running+IntermediateFull.GetChunk(FileName,25,Debug=Debug) : Running
Running = ChunkCount >= 26 ? Running+IntermediateFull.GetChunk(FileName,26,Debug=Debug) : Running
Running = ChunkCount >= 27 ? Running+IntermediateFull.GetChunk(FileName,27,Debug=Debug) : Running
Running = ChunkCount >= 28 ? Running+IntermediateFull.GetChunk(FileName,28,Debug=Debug) : Running
Running = ChunkCount >= 29 ? Running+IntermediateFull.GetChunk(FileName,29,Debug=Debug) : Running
Running = ChunkCount >= 30 ? Running+IntermediateFull.GetChunk(FileName,30,Debug=Debug) : Running
Running = ChunkCount >= 31 ? Running+IntermediateFull.GetChunk(FileName,31,Debug=Debug) : Running
Running = ChunkCount >= 32 ? Running+IntermediateFull.GetChunk(FileName,32,Debug=Debug) : Running
Running = ChunkCount >= 33 ? Running+IntermediateFull.GetChunk(FileName,33,Debug=Debug) : Running
Running = ChunkCount >= 34 ? Running+IntermediateFull.GetChunk(FileName,34,Debug=Debug) : Running
Running = ChunkCount >= 35 ? Running+IntermediateFull.GetChunk(FileName,35,Debug=Debug) : Running
Running = ChunkCount >= 36 ? Running+IntermediateFull.GetChunk(FileName,36,Debug=Debug) : Running
Running = ChunkCount >= 37 ? Running+IntermediateFull.GetChunk(FileName,37,Debug=Debug) : Running
Running = ChunkCount >= 38 ? Running+IntermediateFull.GetChunk(FileName,38,Debug=Debug) : Running
Running = ChunkCount >= 39 ? Running+IntermediateFull.GetChunk(FileName,39,Debug=Debug) : Running
Running = ChunkCount >= 40 ? Running+IntermediateFull.GetChunk(FileName,40,Debug=Debug) : Running
Running = ChunkCount >= 41 ? Running+IntermediateFull.GetChunk(FileName,41,Debug=Debug) : Running
Running = ChunkCount >= 42 ? Running+IntermediateFull.GetChunk(FileName,42,Debug=Debug) : Running
Running = ChunkCount >= 43 ? Running+IntermediateFull.GetChunk(FileName,43,Debug=Debug) : Running
Running = ChunkCount >= 44 ? Running+IntermediateFull.GetChunk(FileName,44,Debug=Debug) : Running
Running = ChunkCount >= 45 ? Running+IntermediateFull.GetChunk(FileName,45,Debug=Debug) : Running
Running = ChunkCount >= 46 ? Running+IntermediateFull.GetChunk(FileName,46,Debug=Debug) : Running
Running = ChunkCount >= 47 ? Running+IntermediateFull.GetChunk(FileName,47,Debug=Debug) : Running
Running = ChunkCount >= 48 ? Running+IntermediateFull.GetChunk(FileName,48,Debug=Debug) : Running
Running = ChunkCount >= 49 ? Running+IntermediateFull.GetChunk(FileName,49,Debug=Debug) : Running
Running = ChunkCount >= 50 ? Running+IntermediateFull.GetChunk(FileName,50,Debug=Debug) : Running
Running = ChunkCount >= 51 ? Running+IntermediateFull.GetChunk(FileName,51,Debug=Debug) : Running
Running = ChunkCount >= 52 ? Running+IntermediateFull.GetChunk(FileName,52,Debug=Debug) : Running
Running = ChunkCount >= 53 ? Running+IntermediateFull.GetChunk(FileName,53,Debug=Debug) : Running
Running = ChunkCount >= 54 ? Running+IntermediateFull.GetChunk(FileName,54,Debug=Debug) : Running
Running = ChunkCount >= 55 ? Running+IntermediateFull.GetChunk(FileName,55,Debug=Debug) : Running
Running = ChunkCount >= 56 ? Running+IntermediateFull.GetChunk(FileName,56,Debug=Debug) : Running
Running = ChunkCount >= 57 ? Running+IntermediateFull.GetChunk(FileName,57,Debug=Debug) : Running
Running = ChunkCount >= 58 ? Running+IntermediateFull.GetChunk(FileName,58,Debug=Debug) : Running
Running = ChunkCount >= 59 ? Running+IntermediateFull.GetChunk(FileName,59,Debug=Debug) : Running
Running = ChunkCount >= 60 ? Running+IntermediateFull.GetChunk(FileName,60,Debug=Debug) : Running
Running = ChunkCount >= 61 ? Running+IntermediateFull.GetChunk(FileName,61,Debug=Debug) : Running
Running = ChunkCount >= 62 ? Running+IntermediateFull.GetChunk(FileName,62,Debug=Debug) : Running
Running = ChunkCount >= 63 ? Running+IntermediateFull.GetChunk(FileName,63,Debug=Debug) : Running
Running = ChunkCount >= 64 ? Running+IntermediateFull.GetChunk(FileName,64,Debug=Debug) : Running
Running = ChunkCount >= 65 ? Running+IntermediateFull.GetChunk(FileName,65,Debug=Debug) : Running
Running = ChunkCount >= 66 ? Running+IntermediateFull.GetChunk(FileName,66,Debug=Debug) : Running
Running = ChunkCount >= 67 ? Running+IntermediateFull.GetChunk(FileName,67,Debug=Debug) : Running
Running = ChunkCount >= 68 ? Running+IntermediateFull.GetChunk(FileName,68,Debug=Debug) : Running
Running = ChunkCount >= 69 ? Running+IntermediateFull.GetChunk(FileName,69,Debug=Debug) : Running
Running = ChunkCount >= 70 ? Running+IntermediateFull.GetChunk(FileName,70,Debug=Debug) : Running
Running = ChunkCount >= 71 ? Running+IntermediateFull.GetChunk(FileName,71,Debug=Debug) : Running
Running = ChunkCount >= 72 ? Running+IntermediateFull.GetChunk(FileName,72,Debug=Debug) : Running
Return(Running)
}

Function GetChunk(clip input, string "Filename", int "ChunkNo", bool "Debug") #Internal function for ChunkLoad
{
Debug = Default(Debug, False)
DS = Debug ? " INSERTED CHUNK" : ""
CString = String("_"+String(ChunkNo))
TrimStart = ChunkNo < 2 ? 0 : (2000 * (ChunkNo - 1)) + 1
TrimEnd = 2000 * ChunkNo
Chunk = input.Trim(TrimStart,Min(TrimEnd, input.FrameCount))
Chunk = Exist(FileName+"_"+String(ChunkNo)+".mov") ? LSMASHVideoSource(FileName+"_"+String(ChunkNo)+".mov").KillAudio.AssumeFPS(input.FrameRateNumerator / (input.FrameRateDenominator * 1.0)).Text(DS).Trim(0,1999) : Chunk
Chunk = Exist(FileName+"_"+String(ChunkNo)+".mp4") ? LSMASHVideoSource(FileName+"_"+String(ChunkNo)+".mov").KillAudio.AssumeFPS(input.FrameRateNumerator / (input.FrameRateDenominator * 1.0)).Text(DS).Trim(0,1999): Chunk
Return(Chunk)
}

Function StripCrop(clip input, int "StripWidth", int "StripNo", int "TotalStrips") #For Analysis pass; processing vectorscopes
{MaxSideCrop = input.Width - StripWidth
SideCrop = Round((MaxSideCrop * 1.0) * ((StripNo - 1.0) / (TotalStrips - 1.0)))
Return( Input.CropSimple(SideCrop, 0, (MaxSideCrop - SideCrop), 0) )}

Function UnsharpMasking(clip input, float "Str", int "Radius", bool "Debug")
{Str = Default(Str, 0.1)
Radius = Default(Radius, 20)
Debug = Default(Debug, False)

SharpenedColor = mt_makediff(input.Grayscale, input.Grayscale.FastBlur(Radius, Gamma=False))
UnsharpColor = Overlay(input, SharpenedColor, Mode="HardLight", Opacity=Str).MergeChroma(input)
SharpenedGrayscale = mt_makediff(input, input.FastBlur(Radius, Gamma=False))
UnsharpGrayscale = Overlay(input, SharpenedGrayscale, Mode="HardLight", Opacity=Str)

Unsharp = input.IsY ? UnsharpGrayscale : UnsharpColor
DebugView = FlipFlop(input, Unsharp.text(" Unsharp masked"))
Return(Debug ? DebugView : Unsharp)}

Function SkinProtectNR(clip input, float "Str", float "NRMin", float "BM3DSigma", float "NearDarkProtectStr", bool "UseTemporalDegrain2", bool "Debug")
{Str = Default(Str, 0.8)
NearDarkProtectStr = Default(NearDarkProtectStr, 0.7)
BM3DSigma = Default(BM3DSigma, 3.0)
NRMin = Default(NRMin, 0.0)
UseTemporalDegrain2 = Default(UseTemporalDegrain2, False)
Debug = Default(Debug, False)
Bt = input.BitsPerComponent
Mx = Bt == 8 ? 255 : Bt == 10 ? 1023 : Bt == 12 ? 4095 : Bt == 14 ? 16383 : Bt == 16 ? 65535 : 255

DenoiseClip = UseTemporalDegrain2 ? input.TemporalDegrain2(degrainTR=1, grainLevel=1, postFFT=0, postSigmaC=1) : input.z_ConvertFormat(Pixel_type="YUV444PS").BM3D_CUDA(Chroma=True, sigma=BM3DSigma, Radius=3).BM3D_VAggregate(radius=3).ToWorkingFormat(Bits=Bt) #Create denoised clip
SkinMaskL1 = DenoiseClip.MaskHS(startHue=105, endHue=155,minSat=5, maxSat=25, Coring=False).ToMask(LtoF=False, Bits=Bt).Shrink.Grow(2).SoftGrow(2)
SkinMaskL2 = DenoiseClip.MaskHS(startHue=100, endHue=160,minSat=3, maxSat=30, Coring=False).ToMask(LtoF=False, Bits=Bt).Shrink.Grow(2).SoftGrow(2)
SkinMaskL3 = DenoiseClip.MaskHS(startHue=95, endHue=165,minSat=3, maxSat=30, Coring=False).ToMask(LtoF=False, Bits=Bt).Shrink.Grow(2).SoftGrow(2)
SkinMask = OverlayAdd(SkinMaskL1, SkinMaskL2, Opacity=0.333).OverlayAdd(SkinMaskL3, Opacity=0.333).FastBlurNG(4).Levels(0,1,Mx,Round(Mx * (1 - Str)),Mx, Coring=False).Invert
NearDarkMask = Input.ToMask(Bits=Bt).LevelsSimple(0.15, 0.25).LevelsMinMax((1 - NearDarkProtectStr),1)
SpaceMask = Input.ToMask(Bits=Bt).Levels((0.0078*Mx),1,0.0235*Mx,Mx,0, Coring=False).Grow(1).SoftGrow(1)
TotalMask = SkinMask.OverlayDarken(NearDarkMask).OverlayLighten(SpaceMask).LevelsMinMax(NRMin,1)

MaskedDenoised = mt_merge(Input, DenoiseClip, TotalMask, Luma=True).MergeChroma(DenoiseClip)
NRDebug = TotalMask.FromMask(Bits=Bt).Text(" Str: "+String(Str)).StackHorizontal(ConditionalFilter(Input, Input.Text(" RAW"), MaskedDenoised.Text("         PROCESSED"), "current_frame % 8", "<", "4"))

Return(Debug ? NRDebug : MaskedDenoised)}

Function CubeMix(clip input, String "LUT", float "Opacity")
{WorkingClip = Opacity >= 1.0 ? input.Cube(LUT) : Overlay(input, input.Cube(LUT), Opacity=Opacity)
Return(WorkingClip)}

Function Timestamp(clip input, String "Title", float "FPS")
{FPS = Default(FPS, -1.0)
Global Title = Default(Title, "")
Global WorkingFPS = FPS <= 0 ? input.Framerate : FPS
WorkingClip = input.ScriptClip("""
TimeSeconds = (current_frame / WorkingFPS).Fmod(60.0)
TimeMinutes = (current_frame / WorkingFPS).Int / 60
Subtitle(" \n "+Title+"  #"+String(current_frame)+" | "+String(TimeMinutes)+":"+String(TimeSeconds, "%02.1f"), text_color=color_white, lsp=10, align=8)  
""")
Return(WorkingClip)}

Function TwinkleMask(clip input, float "LowThresh", float "HighThresh")
{LowThresh = Default(LowThresh, 0.8)
HighThresh = Default(HighThresh, 0.95)
TwinkleSource = input.ToMask.LevelsSimple(LowThresh,0.95)
TwinkleThreeThirdsSource = TwinkleSource.LevelsSimple(0,0.01)
TwinkleThreeThirdsRange3 = mt_hysteresis(TwinkleThreeThirdsSource.mt_inpand().mt_inpand().mt_inpand(), TwinkleThreeThirdsSource)
TwinkleThreeThirdsRange2 = mt_hysteresis(TwinkleThreeThirdsSource.mt_inpand().mt_inpand(), TwinkleThreeThirdsSource)
TwinkleThreeThirdsRange1 = mt_hysteresis(TwinkleThreeThirdsSource.mt_inpand(), TwinkleThreeThirdsSource)
TwinkleThreeThirdsRangeMask = TwinkleThreeThirdsRange1.Amp(0.333).OverlayAdd(TwinkleThreeThirdsRange2.Amp(0.667)).OverlayAdd(TwinkleThreeThirdsRange3)
TwinkleTwoThirdsSource = TwinkleSource.LevelsSimple(0.33,0.34)
TwinkleTwoThirdsRange3 = mt_hysteresis(TwinkleTwoThirdsSource.mt_inpand().mt_inpand().mt_inpand(), TwinkleTwoThirdsSource)
TwinkleTwoThirdsRange2 = mt_hysteresis(TwinkleTwoThirdsSource.mt_inpand().mt_inpand(), TwinkleTwoThirdsSource)
TwinkleTwoThirdsRange1 = mt_hysteresis(TwinkleTwoThirdsSource.mt_inpand(), TwinkleTwoThirdsSource)
TwinkleTwoThirdsRangeMask = TwinkleTwoThirdsRange1.Amp(0.333).OverlayAdd(TwinkleTwoThirdsRange2.Amp(0.667)).OverlayAdd(TwinkleTwoThirdsRange3)
TwinkleOneThirdsSource = TwinkleSource.LevelsSimple(0.66,0.67)
TwinkleOneThirdsRange3 = mt_hysteresis(TwinkleOneThirdsSource.mt_inpand().mt_inpand().mt_inpand(), TwinkleOneThirdsSource)
TwinkleOneThirdsRange2 = mt_hysteresis(TwinkleOneThirdsSource.mt_inpand().mt_inpand(), TwinkleOneThirdsSource)
TwinkleOneThirdsRange1 = mt_hysteresis(TwinkleOneThirdsSource.mt_inpand(), TwinkleOneThirdsSource)
TwinkleOneThirdsRangeMask = TwinkleOneThirdsRange1.Amp(0.333).OverlayAdd(TwinkleOneThirdsRange2.Amp(0.667)).OverlayAdd(TwinkleOneThirdsRange3)
TwinkleMask = TwinkleSource.OverlaySubtract(TwinkleThreeThirdsRangeMask).Amp(0.333).OverlayLighten(TwinkleSource.LevelsSimple(0.33,1).OverlaySubtract(TwinkleTwoThirdsRangeMask).Amp(0.667)).OverlayLighten(TwinkleSource.LevelsSimple(0.66,1).OverlaySubtract(TwinkleOneThirdsRangeMask))
Return(TwinkleMask)
}

Function ChromaAlign(clip input, float "Uy", float "Ux", float "Vy", float "Vx", bool "Debug") #Offsets chroma channels around by subpixel amounts; output will be YUV444
{Debug = Default(Debug, False)
WorkingClip = input.ConvertToYUV444
PreChromaOffset = WorkingClip
ApplyChromaShift = (Uy != 0 || Vy != 0 || Ux != 0 || Vx != 0)

WorkingClip = ApplyChromaShift ? CombinePlanes(WorkingClip, WorkingClip.ExtractU.Spline64Resize(WorkingClip.width, WorkingClip.height, (0 - Ux), Uy, (WorkingClip.width+(0 - Ux)), (WorkingClip.height+Uy)), WorkingClip.ExtractV.Spline64Resize(WorkingClip.width, WorkingClip.height, (0 - Vx), Vy, (WorkingClip.width+(0 - Vx)), (WorkingClip.height+Vy)), planes="YUV", source_planes="YYY", sample_clip=WorkingClip) : WorkingClip

DebugString = String(" | V: "+String(Vx,"%2.1f")+"x "+String(Vy,"%2.1f")+"y | U: "+String(Ux,"%2.1f")+"x "+String(Uy,"%2.1f")+"y ")
WorkingClip = Debug ? FlipFlop(PreChromaOffset.Tweak(Sat=2,Bright=16).Text(" x "+DebugString), WorkingClip.Past.Tweak(Sat=2,Bright=16).Text("  o"+DebugString)) : WorkingClip
Return(WorkingClip)}

Function UpscaleDuo(clip Near, clip Far, clip Depth, float "NearDepth", bool "Debug") #Upscale integration with Iris2, Proteus4, and a depth map
{NearDepth = Default(NearDepth, 0.5)
Debug = Default(Debug, False)
WRX = Near.Width
WRY = Near.Height
Bt = Near.BitsPerComponent
WorkingDepth = Depth.IsY ? Depth : Depth.ToMask(Bits=Bt)

WorkingDepth = WorkingDepth.SmartResize(480,480).Grow(1).SoftGrow(2).Blur(1).SmartResize(WRX,WRY).LevelsSimple(NearDepth,(1.0 - ((1.0 - NearDepth) * 0.5))) #Possible real res of a DaVinci Resolve depth map is 384x384 with AR crop

Return( Debug ? Interleave(Near.Text(" Near"), mt_merge(Far.MatchSize(Near), Near.Colorize, WorkingDepth, Luma=True).Text(" Near (colorized) + Far")) : mt_merge(Far.MatchSize(Near), Near, WorkingDepth, Luma=True) )
}

Function GaiaFill(clip Base, clip Gaia, clip MaskSource, bool "Debug") #Use a Topaz Gaia pass as a gap-filler for restoring e.g. skin textures. MaskSource shouldn't itself be a mask, but a video that is used to build the masks; in other words, Base and MaskSource can be the same in most cases.
{Debug = Default(Debug, False)
Bt = Base.BitsPerComponent

GaiaIMaskEdge = MaskSource.EdgeMap(Chroma=4, Amp=4, CropSides=0).Grow(2).SoftGrow(2).Blur(1)
GaiaIMaskContrast = MaskSource.ContrastMap(Amp=4, Scoop=0.15, CropSides=0).Grow().SoftGrow(2).Blur(1)
GaiaIDarkMask = MaskSource.ToMask.LevelsFloat(0.03,1.0,0.06,1.0,0.0).Grow(1).mt_inflate() #excludes Gaia
GaiaFinalMask = GaiaIMaskContrast.OverlayLighten(GaiaIMaskEdge).OverlayLighten(GaiaIDarkMask) #Creates Gaia exclusion mask

WorkingClip = Bt == 10 ? mt_merge(Gaia, Base, GaiaFinalMask, Luma=True) : mt_merge(Gaia, Base, GaiaFinalMask.ToMask(LtoF=False, Bits=Bt), Luma=True) #Final merge, and adapt to different bit depths

WorkingClip = Debug ? StackVertical(StackHorizontal(GaiaIMaskEdge.HalfResize.Text(" Edges"), GaiaIMaskContrast.HalfResize.Text(" Contrast")), StackHorizontal(GaiaIDarkMask.HalfResize.Text(" Darkness"), GaiaFinalMask.HalfResize.Invert.Text(" FINAL MASK (shown inverted; white = Gaia)"))).FromMask(Bits=Bt).StackHorizontal(FlipFlop(WorkingClip.Text("  o"), Base.Text(" x "))) : WorkingClip

Return(WorkingClip)}

Function RainbowMask(clip input, float "ChromaMotionStr", bool "Debug")
{ChromaMotionStr = Default(ChromaMotionStr, 0.3)
Debug = Default(Debug, False)
ChromaMotionScoop = 0.1

ChromaMotionMask = mt_makediff(input.Past(1).HalfResize, input.HalfResize, Y=2,U=3,V=3)
ChromaDiffMath = String("x 128 - abs "+String(Round(16 * ChromaMotionStr))+" *")
ChromaMotionMask = OverlayAdd(mt_lut(ChromaMotionMask.UtoY.ToMask(LtoF=False), ChromaDiffMath, scale_inputs="intf"), mt_lut(ChromaMotionMask.VtoY.ToMask(LtoF=False), ChromaDiffMath, scale_inputs="intf")).LevelsSimple(ChromaMotionScoop, 1.0)
RainbowMask = OverlayMultiply(ChromaMotionMask.DoubleResize.Grow(1), input.EdgeMap(CropSides=4, Chroma=0.0, Scoop=0.1).Grow(3).SoftGrow(2))

Return(Debug ? StackHorizontal(input.ToWorkingFormat, RainbowMask.FromMask) : RainbowMask)}

Function RainbowMaskTwoClips(clip input, clip filtered, float "ChromaDiffStr", bool "Debug") #Creates a rainbow mask by comparing two clips, the 2nd of which is prefiltered
{ChromaDiffStr = Default(ChromaDiffStr, 0.5)
Debug = Default(Debug, False)
ChromaDiffScoop = 0.05

ChromaMotionMask = mt_makediff(input.HalfResize, filtered.HalfResize, Y=2,U=3,V=3)
ChromaDiffMath = String("x 128 - abs "+String(Round(16 * ChromaDiffStr))+" *")
ChromaMotionMask = OverlayAdd(mt_lut(ChromaMotionMask.UtoY.ToMask(LtoF=False), ChromaDiffMath, scale_inputs="intf"), mt_lut(ChromaMotionMask.VtoY.ToMask(LtoF=False), ChromaDiffMath, scale_inputs="intf")).LevelsSimple(ChromaDiffScoop, 1.0)
RainbowMask = OverlayMultiply(ChromaMotionMask.DoubleResize.Grow(1), input.EdgeMap(CropSides=4, Chroma=0.0, Scoop=0.1).Grow(3).SoftGrow(2))

Return(Debug ? StackVertical(StackHorizontal(input.ToWorkingFormat, RainbowMask.FromMask.Text(" Final Mask")), StackHorizontal(filtered.ToWorkingFormat.Text(" Filtered"), ChromaMotionMask.DoubleResize.FromMask.Text(" Diff Mask"))) : RainbowMask)}


Function DotCrawlMask(clip input, float "Sensitivity", bool "Debug", clip "ChromaSource")
{
  Sensitivity = Default(Sensitivity, 1.0)
  Sensitivity = Sensitivity.Max(0).Min(1)
  Debug = Default(Debug, False)

  Bt = input.BitsPerComponent
  UseChromaSource = Defined(ChromaSource)

  work8 = input.ToWorkingFormat(Bits=8)
  chroma8 = UseChromaSource ? ChromaSource.ToWorkingFormat(Bits=8) : work8

  Thr1 = Round(((1 - Sensitivity) * 10) + 1)
  Thr2 = Round(((1 - Sensitivity) * 15) + 3)
  Thr3 = Round(((1 - Sensitivity) * 20) + 6)

  DebugStringChroma = UseChromaSource ? " + Alt. ChromaSource" : " No alt. ChromaSource"
  DebugString = String(" DotCrawlMask debug | Sens " + String(Round(Sensitivity * 100)) + "% (Thresholds: " + String(Thr1) + "," + String(Thr2) + "," + String(Thr3) + ")" + DebugStringChroma)

  DotCrawlColorEdgeMask = chroma8.mt_edge(thY1=0,thY2=255,thC1=0,thC2=255,Mode="prewitt",Chroma="process")
  DotCrawlColorEdgeMask = Overlay(DotCrawlColorEdgeMask.VtoY.ToMask(Bits=8),DotCrawlColorEdgeMask.UtoY.ToMask(Bits=8),mode="Add").mt_expand(mode="horizontal").mt_inflate().Levels(0,2,64,0,255,coring=False)

  base0 = Overlay(Overlay(work8.ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr3,chroma=True,expand=True),work8.ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr2,chroma=True,expand=True),opacity=0.5),work8.ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr1,chroma=False,expand=True),opacity=0.333333).TurnLeft
  base1 = Overlay(Overlay(work8.Future(1).ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr3,chroma=True,expand=True),work8.Future(1).ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr2,chroma=True,expand=True),opacity=0.5),work8.Future(1).ToMask(Bits=8).TurnRight.CombMask2(cthresh=Thr1,chroma=False,expand=True),opacity=0.333333).TurnLeft

  DotCrawlMaskBase = Overlay(base1,base0,mode="Add")
  DotCrawlMask = Overlay(DotCrawlMaskBase.mt_expand(mode="horizontal").mt_inflate().Levels(0,2,255,0,255,coring=False),DotCrawlColorEdgeMask,mode="Multiply")

  EdgeDebug = DotCrawlColorEdgeMask.HalfResize.FromMask(Bits=Bt)

  Return(Debug ? StackHorizontal(input.ToWorkingFormat(Bits=Bt),DotCrawlMask.FromMask(Bits=Bt).Text(DebugString),EdgeDebug.AddBorders(0,0,0,(DotCrawlMask.Height-EdgeDebug.Height)).Text(" Chroma edges only")) : DotCrawlMask.ConvertBits(Bt))
}



Function Insert(clip Base, clip Insertion, int "StartFrame", bool "TrimLength", bool "Debug") #Overwrites clip 1's frames at position with clip 2's frames
{TrimLength = Default(TrimLength, True)
StartFrame = Default(StartFrame, 0)
Debug = Default(Debug, False)

Base = Debug ? Base.HalfResize.Text(" Base") : Base
Insertion = Debug ? Insertion.HalfResize.Text(" Insertion") : Insertion
WorkingClip = StartFrame == 0 ? Insertion : Base.Trim(0,(StartFrame - 1))+Insertion #Preroll and insertion
BasePostRoll = Base.Trim((Insertion.FrameCount + StartFrame), Base.FrameCount)
WorkingClip = WorkingClip.FrameCount < Base.FrameCount ? WorkingClip+BasePostRoll : WorkingClip #Postroll
WorkingClip = TrimLength ? WorkingClip.Trim(0,Base.FrameCount) : WorkingClip #TrimLength
WorkingClip = Debug ? StackVertical(WorkingClip, Base) : WorkingClip

Return(WorkingClip)}


Function EasyTG2(clip input, int "Str", bool "Debug", bool "grainLevelSetup") #http://avisynth.nl/index.php/TemporalDegrain2#Usage
{Str = Default(Str, 5)
Debug = Default(Debug, False)
grainLevelSetup = Default(grainLevelSetup, False)
Str == 0 ? Input.TemporalDegrain2(degrainTR=0, postFFT=0, postSigma=0, grainLevelSetup=grainLevelSetup) : Input
Str == 1 ? TemporalDegrain2(degrainTR=0, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 2 ? TemporalDegrain2(degrainTR=1, grainLevel=-1, postFFT=0, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 3 ? TemporalDegrain2(degrainTR=1, grainLevel=0, postFFT=0, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 4 ? TemporalDegrain2(degrainTR=1, grainLevel=0, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 5 ? TemporalDegrain2(degrainTR=1, grainLevel=1, postFFT=0, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 6 ? TemporalDegrain2(degrainTR=1, grainLevel=1, postFFT=0, postSigma=2, grainLevelSetup=grainLevelSetup) : Last
Str == 7 ? TemporalDegrain2(degrainTR=1, grainLevel=1, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 8 ? TemporalDegrain2(degrainTR=1, grainLevel=1, postFFT=1, postSigma=2, grainLevelSetup=grainLevelSetup) : Last
Str == 9 ? TemporalDegrain2(degrainTR=1, grainLevel=2, postFFT=0, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 10 ? TemporalDegrain2(degrainTR=1, grainLevel=2, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 11 ? TemporalDegrain2(degrainTR=1, grainLevel=2, postFFT=1, postSigma=2, grainLevelSetup=grainLevelSetup) : Last
Str == 12 ? TemporalDegrain2(degrainTR=2, grainLevel=2, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 13 ? TemporalDegrain2(degrainTR=2, grainLevel=2, postFFT=1, postSigma=2, grainLevelSetup=grainLevelSetup) : Last
Str == 14 ? TemporalDegrain2(degrainTR=2, grainLevel=3, postFFT=1, postSigma=1, grainLevelSetup=grainLevelSetup) : Last
Str == 15 ? TemporalDegrain2(degrainTR=2, grainLevel=3, postFFT=1, postSigma=2, grainLevelSetup=grainLevelSetup) : Last

Return(Debug ? Interleave(Input, Last.Text(" NR")) : Last)}

