LSMASHVideoSource("DS9_CivilDefense.mov").AssumeTFF().Crop(0, 6, 0, -2)

Trim(20880, 20897) 

fmtc_bitdepth(32).ConvertToPlanarRGB(matrix="601:l").RIFE(model=70, fps_num=24000, fps_den=1001).ConvertToYUV422(matrix="601:l").fmtc_bitdepth(10)