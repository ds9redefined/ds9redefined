LSMASHVideoSource("DS9_CivilDefense.mov").AssumeTFF().Crop(0, 6, 0, -2)

DoubleWeave()
Pulldown(0, 3)

Trim(16451, 16702) 
ASTDRmc(tempsoftrad=1, tempsoftth=15, tempsoftsc=1)