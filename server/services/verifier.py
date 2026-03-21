"""
Chromaprint-based audio fingerprint generation and comparison.

Requires fpcalc from libchromaprint-tools:
  apt-get install libchromaprint-tools
"""

import os
import subprocess
import tempfile
import urllib.request
from typing import Optional


def _fpcalc(file_path: str) -> Optional[str]:
    """Run fpcalc and return the raw fingerprint integer list as a comma-separated string."""
    try:
        result = subprocess.run(
            ["fpcalc", "-raw", file_path],
            capture_output=True,
            text=True,
            timeout=30,
        )
        for line in result.stdout.splitlines():
            if line.startswith("FINGERPRINT="):
                return line.split("=", 1)[1].strip()
    except (FileNotFoundError, subprocess.TimeoutExpired):
        pass
    return None


def fingerprint_file(file_path: str) -> Optional[str]:
    """Return a raw Chromaprint fingerprint string for the given audio file, or None on failure."""
    return _fpcalc(file_path)


def compare_fingerprints(fp1: str, fp2: str) -> float:
    """
    Compare two raw Chromaprint fingerprint strings (comma-separated integers).
    Returns a similarity score in [0.0, 1.0] based on the fraction of matching bits
    across the shorter of the two fingerprints.
    """
    try:
        vals1 = [int(x) for x in fp1.split(",")]
        vals2 = [int(x) for x in fp2.split(",")]
        length = min(len(vals1), len(vals2))
        if length == 0:
            return 0.0
        # Each 32-bit integer contributes (32 - popcount(a XOR b)) / 32 to the score
        matching = sum(
            (32 - bin(a ^ b).count("1")) / 32
            for a, b in zip(vals1[:length], vals2[:length])
        )
        return matching / length
    except (ValueError, AttributeError):
        return 0.0


def fingerprint_url_preview(preview_url: str) -> Optional[str]:
    """
    Download a short audio preview to a temp file and return its fingerprint.
    Used for Apple Music and Spotify 30-second preview verification.
    """
    with tempfile.NamedTemporaryFile(suffix=".mp3", delete=False) as tmp:
        tmp_path = tmp.name
    try:
        urllib.request.urlretrieve(preview_url, tmp_path)  # noqa: S310
        return fingerprint_file(tmp_path)
    except Exception:
        return None
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
