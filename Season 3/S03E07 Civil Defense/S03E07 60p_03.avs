LSMASHVideoSource("DS9_CivilDefense.mov").AssumeTFF().Crop(0, 6, 0, -2)

QTGMC(Preset="Slower", SourceMatch=3, Lossless=2)

Trim(158578, 158823)

ASTDRmc(tempsoftrad=1, tempsoftth=15, tempsoftsc=1)