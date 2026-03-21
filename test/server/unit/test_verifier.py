"""
Unit tests for services/verifier.py — Chromaprint fingerprint comparison.
"""
import subprocess
from unittest.mock import MagicMock, patch

import pytest


@pytest.fixture(autouse=True)
def _import_verifier():
    """Import is done inside tests so SERVER_ROOT is already on sys.path."""


# ── compare_fingerprints ──────────────────────────────────────────────────────

def test_compare_identical_fingerprints():
    from services.verifier import compare_fingerprints
    fp = "1234567890,987654321,111111111"
    assert compare_fingerprints(fp, fp) == pytest.approx(1.0)


def test_compare_all_zeros():
    from services.verifier import compare_fingerprints
    fp = "0,0,0,0"
    assert compare_fingerprints(fp, fp) == pytest.approx(1.0)


def test_compare_completely_different():
    from services.verifier import compare_fingerprints
    # 0x00000000 vs 0xFFFFFFFF → every bit differs → score 0.0
    fp1 = "0"
    fp2 = str(0xFFFFFFFF)
    assert compare_fingerprints(fp1, fp2) == pytest.approx(0.0)


def test_compare_empty_string_returns_zero():
    from services.verifier import compare_fingerprints
    assert compare_fingerprints("", "") == pytest.approx(0.0)


def test_compare_invalid_input_returns_zero():
    from services.verifier import compare_fingerprints
    assert compare_fingerprints("abc", "def") == pytest.approx(0.0)


def test_compare_uses_shorter_length():
    from services.verifier import compare_fingerprints
    # Both identical for the common prefix — longer list is ignored
    fp1 = "0"
    fp2 = "0,1234567890"
    assert compare_fingerprints(fp1, fp2) == pytest.approx(1.0)


def test_compare_partial_bit_overlap():
    from services.verifier import compare_fingerprints
    # 0b...10 vs 0b...00: one bit differs out of 32 → score close to 1.0
    score = compare_fingerprints("2", "0")
    assert 0.9 < score < 1.0


# ── fingerprint_file ──────────────────────────────────────────────────────────

def test_fingerprint_file_fpcalc_not_found(tmp_path):
    from services.verifier import fingerprint_file
    fake = str(tmp_path / "track.mp3")
    with patch("subprocess.run", side_effect=FileNotFoundError):
        result = fingerprint_file(fake)
    assert result is None


def test_fingerprint_file_fpcalc_timeout(tmp_path):
    from services.verifier import fingerprint_file
    fake = str(tmp_path / "track.mp3")
    with patch("subprocess.run", side_effect=subprocess.TimeoutExpired("fpcalc", 30)):
        result = fingerprint_file(fake)
    assert result is None


def test_fingerprint_file_returns_value(tmp_path):
    from services.verifier import fingerprint_file
    fake = str(tmp_path / "track.mp3")
    mock_result = MagicMock()
    mock_result.stdout = "DURATION=30\nFINGERPRINT=123,456,789\n"
    with patch("subprocess.run", return_value=mock_result):
        result = fingerprint_file(fake)
    assert result == "123,456,789"


def test_fingerprint_file_no_fingerprint_line(tmp_path):
    from services.verifier import fingerprint_file
    fake = str(tmp_path / "track.mp3")
    mock_result = MagicMock()
    mock_result.stdout = "DURATION=30\n"
    with patch("subprocess.run", return_value=mock_result):
        result = fingerprint_file(fake)
    assert result is None
