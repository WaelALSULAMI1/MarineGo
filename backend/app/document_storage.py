"""Private local storage for uploaded listing documents.

Files are named with random server-generated keys and kept in a directory that no route serves.
This suits a single-server university prototype: the files live on one machine's disk, so a deployment
with several servers or short-lived containers would need shared or object storage instead.
"""

import os
import re
import secrets
from collections.abc import AsyncIterator
from dataclasses import dataclass
from pathlib import Path
from typing import Annotated, Literal

from fastapi import Depends

from app.config import Settings, get_settings

DocumentContentType = Literal["application/pdf", "image/jpeg", "image/png"]
EXTENSIONS: dict[DocumentContentType, tuple[str, ...]] = {
    "application/pdf": (".pdf",),
    "image/jpeg": (".jpg", ".jpeg"),
    "image/png": (".png",),
}
KEY_PATTERN = re.compile(r"[0-9a-f]{32}")
TAIL_BYTES = 1024
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


class DocumentTooLarge(Exception):
    pass


def detect_content_type(head: bytes, tail: bytes) -> DocumentContentType | None:
    """Recognises a file from its own bytes: the start signature and a matching end marker.

    The end marker catches truncated uploads. This is a structural check only; it does not prove the
    file is harmless, so downloads are always sent as attachments (see routers/documents.py).
    """
    if head.startswith(b"%PDF-") and b"%%EOF" in tail:
        return "application/pdf"
    if head.startswith(b"\xff\xd8\xff") and tail.rstrip(b"\x00").endswith(b"\xff\xd9"):
        return "image/jpeg"
    if head.startswith(PNG_SIGNATURE) and head[12:16] == b"IHDR" and tail.endswith(b"IEND\xaeB`\x82"):
        return "image/png"
    return None


@dataclass(frozen=True)
class StoredFile:
    key: str
    size: int
    content_type: DocumentContentType | None


class DocumentStorage:
    def __init__(self, root: Path) -> None:
        self.root = root

    def path_for(self, key: str) -> Path:
        # Keys are generated here and validated again, so a stored value can never point outside the root.
        if not KEY_PATTERN.fullmatch(key):
            raise ValueError("invalid storage key")
        return self.root / key

    async def save(self, chunks: AsyncIterator[bytes], max_bytes: int) -> StoredFile:
        """Writes the upload to a new file without holding it in memory, stopping once it exceeds max_bytes."""
        self.root.mkdir(parents=True, exist_ok=True, mode=0o700)
        key = secrets.token_hex(16)
        path = self.path_for(key)
        size = 0
        head = b""
        tail = b""
        descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_BINARY", 0), 0o600)
        try:
            with os.fdopen(descriptor, "wb") as file:
                async for chunk in chunks:
                    size += len(chunk)
                    if size > max_bytes:
                        raise DocumentTooLarge
                    if len(head) < 16:
                        head = (head + chunk)[:16]
                    tail = (tail + chunk)[-TAIL_BYTES:]
                    file.write(chunk)
        except BaseException:
            path.unlink(missing_ok=True)
            raise
        return StoredFile(key, size, detect_content_type(head, tail) if size else None)

    def inspect(self, key: str) -> StoredFile | None:
        """Re-reads a stored file's size and signature, so a missing or damaged file is noticed before review.

        Returns None if the file is missing or cannot be read. Only the first and last bytes are read.
        """
        try:
            with self.path_for(key).open("rb") as file:
                size = os.fstat(file.fileno()).st_size
                head = file.read(16)
                file.seek(max(size - TAIL_BYTES, 0))
                tail = file.read(TAIL_BYTES)
        except OSError:
            return None
        return StoredFile(key, size, detect_content_type(head, tail) if size else None)

    def delete(self, key: str) -> None:
        self.path_for(key).unlink(missing_ok=True)


def get_document_storage(settings: Annotated[Settings, Depends(get_settings)]) -> DocumentStorage:
    return DocumentStorage(settings.document_storage_dir)
