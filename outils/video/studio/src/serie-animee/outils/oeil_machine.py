"""Un œil qui ne sait rien : il décrit une image, sur la machine, sans rien envoyer. Pour vérifier qu'un dessin se comprend sans un mot. Ce n'est pas un humain.
Usage : /opt/outils-video/.venv-oeil/bin/python oeil_machine.py "question 1|question 2" image.png [image2.png…]   (25 à 60 s par question, rien d'autre en même temps)
À installer une fois : un environnement à part (torch, torchvision, transformers, accelerate, pillow), puis le modèle Qwen/Qwen3-VL-4B-Instruct (licence Apache 2.0, 9 Go)."""
import sys
import time

import torch
from transformers import AutoModelForImageTextToText, AutoProcessor

NOM = "Qwen/Qwen3-VL-4B-Instruct"


def main(questions, images):
    torch.set_num_threads(4)
    lit = AutoProcessor.from_pretrained(NOM, local_files_only=True)
    oeil = AutoModelForImageTextToText.from_pretrained(NOM, dtype=torch.bfloat16, local_files_only=True).eval()
    for f in images:
        for q in questions:
            t = time.time()
            x = lit.apply_chat_template([{"role": "user", "content": [{"type": "image", "image": f}, {"type": "text", "text": q}]}], add_generation_prompt=True, tokenize=True, return_dict=True, return_tensors="pt")
            with torch.no_grad():
                y = oeil.generate(**x, max_new_tokens=130, do_sample=False)
            print(f"[{f.split('/')[-1]}] {q}\n   → {lit.decode(y[0][x['input_ids'].shape[1]:], skip_special_tokens=True).strip()}  ({time.time() - t:.0f} s)", flush=True)


if __name__ == "__main__":
    main(sys.argv[1].split("|"), sys.argv[2:])
