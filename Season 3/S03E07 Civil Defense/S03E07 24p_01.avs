LSMASHVideoSource("DS9_CivilDefense.mov").AssumeTFF().Crop(0, 6, 0, -2)

DoubleWeave()
Pulldown(0, 3)

Trim(4215, 4229) 
ASTDRmc(tempsoftrad=1, tempsoftth=15, tempsoftsc=1)