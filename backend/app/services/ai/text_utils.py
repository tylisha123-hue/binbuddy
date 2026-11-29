"""Tokenisation that works for English and Devanagari (Hindi).

Python's \\w does not include Devanagari vowel signs (matras), so r"\\w+" splits
"कचरा" into "कचर". We split on whitespace and punctuation instead.
"""

import re

_SPLIT = re.compile(r"[\s.,!?;:\"'()\[\]{}<>/\\|।॥…“”‘’]+")


def tokenize(text: str) -> list[str]:
    return [t.lower() for t in _SPLIT.split(text) if t]
