"""Restore and audit an editable Compositor fixture exported by xcresulttool."""

import argparse
import base64
import hashlib
import json
import re
import struct
from pathlib import Path


COMPOSITE = "composite.png"
MANIFEST = "baseline.comp/manifest.json"
IMAGE = re.compile(r"baseline\.comp/images/[0-9a-f-]{36}(?:\.mask)?\.png", re.I)
SAMPLES = {
    "prototype": ("ec71c69046538bb14abf7366286b2b3eba1b5b95", (320, 224), "Compositor baseline"),
    "iosps": ("61f36281e449691984189e52cfb186a225e8a771", (451, 300), "合成基准"),
}


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def png_size(data):
    require(data.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"), "Invalid PNG header")
    return struct.unpack_from(">II", data, 16)


def read_fixture(attachments, name, sha):
    expected_sha, expected_size, expected_text = SAMPLES[name]
    require(sha == expected_sha, f"Unexpected {name} source SHA")
    index = json.loads((attachments / "manifest.json").read_bytes())
    candidates = [
        attachment["exportedFileName"]
        for test in index
        if test["testIdentifier"] == "MigrationBaselineTests/testWriteEditableBaselineAndComposite()"
        for attachment in test["attachments"]
        if not attachment["isAssociatedWithFailure"]
        and attachment["suggestedHumanReadableName"].startswith("compositor-migration-baseline_")
    ]
    require(len(candidates) == 1 and Path(candidates[0]).name == candidates[0], "Expected one test fixture attachment")
    encoded = json.loads((attachments / candidates[0]).read_bytes())
    files = {path: base64.b64decode(data, validate=True) for path, data in encoded.items()}
    require(COMPOSITE in files and MANIFEST in files, "Incomplete fixture")
    require(all(path in (COMPOSITE, MANIFEST) or IMAGE.fullmatch(path) for path in files), "Unexpected packaged path")
    manifest = json.loads(files[MANIFEST])
    require(b"content/private" not in files[MANIFEST].lower(), "Private path in manifest")
    require(manifest["format"] == "com.compositor.project", "Invalid Comp format")
    require((manifest["width"], manifest["height"]) == png_size(files[COMPOSITE]) == expected_size, "Invalid composite size")
    layers = manifest["layers"]
    require(len({layer["id"] for layer in layers}) == len(layers), "Duplicate editable layer")
    require(any((layer.get("text") or {}).get("content") == expected_text for layer in layers), "Missing editable text")
    require(any(layer.get("maskFile") for layer in layers), "Missing editable mask")
    if name == "prototype":
        require(any(layer.get("adjustment") for layer in layers), "Missing editable adjustment layer")
    else:
        require(len(layers) == 4 and any(layer["name"].startswith("贴纸") for layer in layers), "Missing independent IOSPS sticker layer")
    references = {
        "baseline.comp/images/" + layer[key]
        for layer in layers
        for key in ("imageFile", "maskFile")
        if layer.get(key)
    }
    require(references == files.keys() - {COMPOSITE, MANIFEST}, "Manifest references do not match package contents")
    for path in references:
        width, height = png_size(files[path])
        require(width > 0 and height > 0, f"Empty PNG at {path}")
    return files, manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("attachments", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("sample", choices=SAMPLES)
    parser.add_argument("sha")
    arguments = parser.parse_args()
    files, manifest = read_fixture(arguments.attachments, arguments.sample, arguments.sha)
    checksums = {}
    for path, data in sorted(files.items()):
        destination = arguments.output / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
        checksums[path] = hashlib.sha256(data).hexdigest()
    summary = {
        "sample": arguments.sample,
        "sourceSHA": arguments.sha,
        "version": manifest["version"],
        "documentID": manifest["documentID"],
        "dimensions": [manifest["width"], manifest["height"]],
        "layers": manifest["layers"],
        "sha256": checksums,
    }
    result = json.dumps(summary, ensure_ascii=False, indent=2) + "\n"
    (arguments.output / "readback.json").write_text(result, encoding="utf-8")
    print(result)


if __name__ == "__main__":
    main()
