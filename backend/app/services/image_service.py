"""Secure image handling for the waste scanner.

* Checks the REAL file type by decoding it (not the file name or the client's content type).
* Rejects files that are too large or decompression bombs.
* Re-encodes to JPEG (max 1280 px). This also removes EXIF data such as GPS location.
"""

import io

from PIL import Image, ImageOps, UnidentifiedImageError

from app.core.config import settings

ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}
MAX_PIXELS = 40_000_000  # guards against decompression bombs
MAX_SIDE = 1280


class InvalidImage(Exception):
    pass


def max_upload_bytes() -> int:
    return settings.max_upload_mb * 1024 * 1024


def normalise_image(data: bytes) -> bytes:
    if not data:
        raise InvalidImage("The image is empty")
    if len(data) > max_upload_bytes():
        raise InvalidImage(f"The image is larger than {settings.max_upload_mb} MB")
    try:
        with Image.open(io.BytesIO(data)) as probe:
            if probe.format not in ALLOWED_FORMATS:
                raise InvalidImage("Only JPEG, PNG or WEBP images are allowed")
            if probe.width * probe.height > MAX_PIXELS:
                raise InvalidImage("The image dimensions are too large")
            probe.verify()  # detects truncated/corrupt files
        with Image.open(io.BytesIO(data)) as img:
            img = ImageOps.exif_transpose(img)  # keep the photo upright, then drop EXIF
            img = img.convert("RGB")
            img.thumbnail((MAX_SIDE, MAX_SIDE))
            out = io.BytesIO()
            img.save(out, format="JPEG", quality=85, optimize=True)
            return out.getvalue()
    except InvalidImage:
        raise
    except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError) as exc:
        raise InvalidImage("The file is not a valid image") from exc
