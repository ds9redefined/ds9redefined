### RIFEGeneratedFrames
### Replaces individual frames AND bracketed frame ranges with RIFE-generated
### frames interpolated from the good frames on either side.
###
###   Single frame  N        -> interpolated from N-1 and N+1 (midpoint)
###   Range         [a b]     -> a..b interpolated from the two good anchors
###                             a-1 and b+1 (L in-betweens across the whole span)
###
### Entries are space-separated and may be mixed, e.g.:
###   frameNumbers="22344 [100 105] 30000 [500 512]"
###
### frameNumbers may instead be a path to a text file, one entry per line:
###   frameNumbers="RIFEGenMap.txt"
###     27317
###     [27327 27328]
### The argument is treated as a file if it ends in ".txt" or does not begin
### with a digit or "[". File mode requires the RT_Stats plugin
### (RT_ReadTxtFromFile); inline string mode does not. "#" starts a comment
### that runs to end of line.
###
### CONSTRAINTS:
###   - A range/frame must have a good frame on BOTH sides, so it cannot touch
###     frame 0 or the last frame.
###   - A long range is interpolated from only its two anchors, so quality
###     degrades as the gap widens (inherent to filling many frames from two).
###
### EXAMPLE USAGE:
###   z_ConvertFormat(pixel_type="RGBPS", colorspace_op="709:709:709:limited=>rgb:709:709:limited").ConvertToPlanarRGB()
###   RIFEGeneratedFrames(frameNumbers="22344 [100 105] 30000")
###   z_ConvertFormat(pixel_type="YUV444P16", colorspace_op="rgb:709:709:limited=>709:709:709:limited")

function RIFEGeneratedFrames(clip Clip, string "frameNumbers") {

    frameNumbers = default(frameNumbers, "")

    # If frameNumbers points to a text file, read it in (requires RT_Stats).
    raw = RGF_IsFile(frameNumbers) ? RT_ReadTxtFromFile(frameNumbers) : frameNumbers

    # Strip "#" comments (to end of line) before line breaks become spaces.
    raw = RGF_StripComments(raw)

    # Normalize the mapping string: whitespace -> spaces, brackets -> standalone tokens
    s = ReplaceStr(raw, Chr(10), " ")
    s = ReplaceStr(s, Chr(13), " ")
    s = ReplaceStr(s, Chr(9),  " ")
    s = ReplaceStr(s, "[", " [ ")
    s = ReplaceStr(s, "]", " ] ")

    return RGF_Walk(Clip, Clip, s)
}


### --- internal helpers ---------------------------------------------------

# Decide whether the argument is a text file path rather than an inline mapping.
# Inline mappings always start with a digit or "[", so this never misfires on
# them and keeps the RT_Stats dependency out of the inline path.
function RGF_IsFile(string s) {
    t = RGF_LStrip(s)
    c = (StrLen(t) == 0) ? "" : LeftStr(t, 1)
    endsTxt   = (StrLen(t) >= 4) && (LCase(RightStr(t, 4)) == ".txt")
    startsMap = (c == "[") || (c >= "0" && c <= "9")
    return endsTxt || (StrLen(t) > 0 && startsMap == false)
}

# Remove "#" comments (each running to the next newline) before newlines are
# flattened. Each pass removes one "#", so recursion terminates.
function RGF_StripComments(string s) {
    h = FindStr(s, "#")
    return (h == 0) ? s : RGF_SC_Cut(s, h)
}

function RGF_SC_Cut(string s, int h) {
    prefix = LeftStr(s, h - 1)
    tail   = MidStr(s, h, StrLen(s) - h + 1)
    nl     = FindStr(tail, Chr(10))
    keep   = (nl == 0) ? "" : MidStr(tail, nl, StrLen(tail) - nl + 1)
    return RGF_StripComments(prefix + keep)
}

# Strip leading spaces.
function RGF_LStrip(string s) {
    return (StrLen(s) == 0) ? s \
        : (LeftStr(s, 1) == " ") ? RGF_LStrip(MidStr(s, 2, StrLen(s) - 1)) \
        : s
}

# First whitespace-delimited token of a left-stripped string.
function RGF_FirstTok(string s) {
    p = FindStr(s, " ")
    return (p == 0) ? s : LeftStr(s, p - 1)
}

# Everything after the first token (not yet left-stripped).
function RGF_RestTok(string s) {
    p = FindStr(s, " ")
    return (p == 0) ? "" : MidStr(s, p + 1, StrLen(s) - p)
}

# Interpolate one range [a b] from anchors a-1 and b+1 and splice into acc.
function RGF_ApplyRange(clip acc, clip base, int a, int b) {
    L = b - a + 1
    A = a - 1
    B = b + 1
    pair = base.Trim(A, A) + base.Trim(B, B)
    fill = pair.RIFE(model=68, factor_num=L + 1, factor_den=1, gpu_thread=4).Trim(1, L)
    fill = fill.AssumeFPS(base)
    return acc.Trim(0, A) + fill + acc.Trim(B, 0)
}

# Walk the token stream, applying each single frame or bracketed range.
function RGF_Walk(clip acc, clip base, string toks) {
    toks = RGF_LStrip(toks)
    return (StrLen(toks) == 0) ? acc \
        : (RGF_FirstTok(toks) == "[") ? RGF_WalkRange(acc, base, toks) \
        : RGF_WalkSingle(acc, base, toks)
}

function RGF_WalkSingle(clip acc, clip base, string toks) {
    n    = Int(Value(RGF_FirstTok(toks)))
    rest = RGF_RestTok(toks)
    return RGF_Walk(RGF_ApplyRange(acc, base, n, n), base, rest)
}

function RGF_WalkRange(clip acc, clip base, string toks) {
    t1   = RGF_LStrip(RGF_RestTok(toks))    # after "["
    aTok = RGF_FirstTok(t1)
    t2   = RGF_LStrip(RGF_RestTok(t1))
    bTok = RGF_FirstTok(t2)
    t3   = RGF_LStrip(RGF_RestTok(t2))       # first token here is "]"
    Assert(RGF_FirstTok(t3) == "]", "RIFEGeneratedFrames: malformed range near '" + aTok + " " + bTok + "'")
    rest = RGF_LStrip(RGF_RestTok(t3))
    a    = Int(Value(aTok))
    b    = Int(Value(bTok))
    return RGF_Walk(RGF_ApplyRange(acc, base, a, b), base, rest)
}
