# Usage : python3 assets/icone/generer_icone.py assets/icone   (nécessite Pillow)
# Icône Teranga Fitness : éclair lime (#C6FF3D) sur fond noir (#0E0F12)
import sys
from PIL import Image, ImageDraw, ImageFilter
SORTIE = sys.argv[1]
FOND, LIME = (14, 15, 18, 255), (198, 255, 61, 255)
ECLAIR = [(13, 2), (4, 14), (11, 14), (10, 22), (19, 10), (12, 10)]  # même tracé que le logo du back-office (grille 24)

def eclair(img, taille_rel, halo=False):
    W = img.width
    s = W * taille_rel / 20          # l'éclair fait ~20 unités de haut
    cx, cy = 11.5, 12                # centre visuel du tracé
    pts = [(W / 2 + (x - cx) * s, W / 2 + (y - cy) * s) for x, y in ECLAIR]
    if halo:  # léger halo lime derrière l'éclair
        h = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(h).polygon(pts, fill=(198, 255, 61, 90))
        img.alpha_composite(h.filter(ImageFilter.GaussianBlur(W * 0.04)))
    ImageDraw.Draw(img).polygon(pts, fill=LIME)

N = 4096  # dessiné en grand puis réduit : bords lissés
# Icône complète (iOS, Android ancien format) : fond plein, pas de transparence
ic = Image.new("RGBA", (N, N), FOND); eclair(ic, 0.62, halo=True)
ic.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{SORTIE}/icone.png")
# Android adaptatif : premier plan transparent, éclair dans la zone sûre (66 % centrale)
fg = Image.new("RGBA", (N, N), (0, 0, 0, 0)); eclair(fg, 0.40)
fg.resize((1024, 1024), Image.LANCZOS).save(f"{SORTIE}/icone_premier_plan.png")
# Écran de démarrage : éclair seul, transparent
sp = Image.new("RGBA", (N, N), (0, 0, 0, 0)); eclair(sp, 0.55)
sp.resize((1024, 1024), Image.LANCZOS).save(f"{SORTIE}/demarrage.png")
print("ok")
