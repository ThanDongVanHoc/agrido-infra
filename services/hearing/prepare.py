"""Fetches the speech model and writes the word lists in the form the recognizer reads."""

from hashlib import sha256
from io import BytesIO
from pathlib import Path
import sys
import tarfile
from urllib.request import urlopen

import sentencepiece

# Apache 2.0, from https://huggingface.co/zzasdf/viet_iter3_pseudo_label
MODEL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/"
    "sherpa-onnx-zipformer-vi-int8-2025-04-20.tar.bz2"
)
CHECKSUM = "48d0fdc9b3515eb9b00c4dfec2883207ee5ebe5c95b1959e7afce87fc3391938"

with urlopen(MODEL, timeout=120) as response:
    archive = response.read()
if sha256(archive).hexdigest() != CHECKSUM:
    sys.exit("The speech model is not the expected file")

target = Path(sys.argv[1])
target.mkdir(parents=True)
with tarfile.open(fileobj=BytesIO(archive)) as files:
    for member in files:
        name = Path(member.name).name
        if member.isfile() and (name == "tokens.txt" or name.endswith((".onnx", ".model"))):
            (target / name).write_bytes(files.extractfile(member).read())

pieces = sentencepiece.SentencePieceProcessor()
pieces.load(str(target / "bpe.model"))
(target / "bpe.vocab").write_text(
    "".join(f"{pieces.id_to_piece(i)}\t{pieces.get_score(i)}\n" for i in range(len(pieces))),
    encoding="utf-8",
)
# The model only knows capital letters.
words = Path("words.txt").read_text(encoding="utf-8").upper()
(target / "words.txt").write_text(words, encoding="utf-8")
