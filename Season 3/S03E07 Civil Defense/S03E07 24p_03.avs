LSMASHVideoSource("DS9_CivilDefense.mov").AssumeTFF().Crop(0, 6, 0, -2)

DoubleWeave()
Pulldown(2, 4)

Trim(24381, 24606) 

ASTDRmc(tempsoftrad=1, tempsoftth=15, tempsoftsc=1)