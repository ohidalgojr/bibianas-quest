"""Recorta uma folha de poses (colunas iguais) em PNGs de MESMO canvas, ancorados nos pés.

Problema que resolve: recortar cada pose pelo próprio retângulo faz os pés mudarem de lugar e a escala variar
a cada troca de quadro (a caminhada "pula"). Aqui todas as poses da folha usam a mesma escala (definida pela
pose de referência em pé) e o mesmo ponto de pés (centro dos pixels de contato com o chão) no pé do canvas.

Uso: python tools/make_pose_set.py <folha.jpg> <pasta_saida> <prefixo> <nome1,nome2,...> [--cols 4]
        [--ref 0] [--height 240] [--canvas 440x330] [--thresh 8] [--colors 48]
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

import make_sprite


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("prefix")
    ap.add_argument("names")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--ref", type=int, default=0)
    ap.add_argument("--height", type=int, default=240)
    ap.add_argument("--canvas", default="440x330")
    ap.add_argument("--thresh", type=float, default=8.0)
    ap.add_argument("--colors", type=int, default=48)
    args = ap.parse_args()
    names = args.names.split(",")
    cw, ch = [int(v) for v in args.canvas.split("x")]
    sheet = Image.open(args.src).convert("RGB")
    cell_w = sheet.width // args.cols
    cells = []
    for c in range(args.cols):
        img = sheet.crop((c * cell_w, 0, (c + 1) * cell_w, sheet.height))
        rgb = np.asarray(img).astype(np.float32)
        mask = make_sprite.build_mask(rgb, args.thresh)
        ys, xs = np.where(mask)
        cells.append((img, mask, int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1))
    ref = cells[args.ref]
    scale = args.height / float(ref[3] - ref[2])
    os.makedirs(args.out, exist_ok=True)
    for index, (img, mask, y0, y1, x0, x1) in enumerate(cells):
        # Pés: centro dos pixels da máscara nos últimos 6% da altura da figura.
        band = max(int((y1 - y0) * 0.06), 4)
        feet_rows = mask[y1 - band:y1]
        fx = float(np.where(feet_rows)[1].mean())
        size = (max(int(round(img.width * scale)), 1), max(int(round(img.height * scale)), 1))
        small = img.resize(size, Image.BOX)
        small_mask = Image.fromarray((mask * 255).astype(np.uint8)).resize(size, Image.BOX)
        alpha = np.asarray(small_mask) > 127
        quant = small.quantize(colors=args.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
        arr = np.asarray(quant).copy()
        edge = ndi.binary_dilation(alpha, iterations=1) & ~alpha
        rgba = np.zeros((size[1], size[0], 4), dtype=np.uint8)
        rgba[..., :3] = arr
        rgba[..., 3] = np.where(alpha, 255, 0)
        rgba[edge] = (10, 11, 15, 255)
        frame = Image.fromarray(rgba, "RGBA")
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        feet_x = fx * scale
        feet_y = y1 * scale
        px = int(round(cw / 2.0 - feet_x))
        py = int(round(ch - 2 - feet_y))
        canvas.alpha_composite(frame, (px, py)) if (px >= 0 and py >= 0) else canvas.paste(frame, (px, py), frame)
        path = os.path.join(args.out, "%s_%s.png" % (args.prefix, names[index]))
        canvas.save(path)
        print("pose", path, "escala %.3f" % scale)


if __name__ == "__main__":
    main()
