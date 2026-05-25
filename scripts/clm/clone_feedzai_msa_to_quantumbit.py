#!/usr/bin/env python3
"""
Clona el DocumentTemplate FeedzaiMSA (.docx) renombrándolo a QuantumBitMSA:

  1. Descarga el binario .docx que está enlazado a la plantilla FeedzaiMSA.
  2. Lo abre como ZIP y, en cada XML interno (word/document.xml, headers,
     footers, footnotes y endnotes), reemplaza las menciones a 'Feedzai' por
     'QuantumBit' preservando capitalización (Feedzai → QuantumBit, FEEDZAI →
     QUANTUMBIT, feedzai → quantumbit).
  3. Identifica la imagen más grande dentro de word/media/ (asumido logo
     principal) y la sustituye por el binario de RLM_quantum_bit_logo.
  4. Guarda el nuevo .docx en /tmp/QuantumBitMSA.docx.
  5. Sube el archivo como ContentVersion vía REST (multipart) y devuelve por
     stdout el ContentDocumentId resultante para que el script Apex de
     creación de la plantilla (scripts/apex/clm/createQuantumBitMSATemplate.apex)
     pueda enlazar el DocumentTemplate.

Uso típico:

    python3 scripts/clm/clone_feedzai_msa_to_quantumbit.py \\
        --target-org vscodeOrg

El script es idempotente: si ya existe un ContentDocument con Title
"QuantumBitMSA" lo deja como está y solo imprime su Id. Para forzar una
nueva versión pasa --force.

Requisitos:
    - Salesforce CLI (`sf`) autenticada contra la org indicada.
    - Python 3.8+ (sólo stdlib: zipfile, re, json, urllib, subprocess).
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path
from typing import Optional, Tuple

SOURCE_TEMPLATE_NAME = "FeedzaiMSA"
TARGET_TEMPLATE_NAME = "QuantumBitMSA"
TARGET_DOC_TITLE = TARGET_TEMPLATE_NAME
LOGO_STATIC_RESOURCE_NAME = "RLM_quantum_bit_logo"

XML_FILES_TO_REWRITE_GLOB = re.compile(
    r"^word/(document|header\d*|footer\d*|footnotes|endnotes|comments|styles|theme/theme\d+)\.xml$",
    re.IGNORECASE,
)

# Mapa de colores hex Feedzai -> QuantumBit (todos en mayúsculas).
# El brand QuantumBit es #173a67 (navy). Se reemplaza el morado claro
# (5B21B6) por el brand y el indigo casi negro (1E1B4B) por una variante
# oscura para mantener jerarquía visual.
COLOR_REPLACEMENTS = {
    "5B21B6": "173A67",  # purple → QuantumBit blue
    "1E1B4B": "0E2342",  # dark indigo → deeper QuantumBit blue
}


def run_sf_json(args: list[str]) -> dict:
    """Run a sf CLI command and parse its --json output."""
    cmd = ["sf", *args, "--json"]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        sys.stderr.write(
            f"[sf-error] cmd={' '.join(cmd)}\nstderr={proc.stderr}\nstdout={proc.stdout}\n"
        )
        raise SystemExit(proc.returncode)
    # sf prints a CLI update warning to stderr; stdout is JSON.
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError as e:
        sys.stderr.write(
            f"[sf-error] failed to parse JSON from sf output: {e}\nstdout={proc.stdout}\n"
        )
        raise


def get_org_auth(target_org: str) -> Tuple[str, str]:
    """Return (instanceUrl, accessToken) for the given org alias/username."""
    res = run_sf_json(["org", "display", "--target-org", target_org])
    data = res.get("result") or {}
    instance_url = data.get("instanceUrl")
    access_token = data.get("accessToken")
    if not instance_url or not access_token:
        raise SystemExit(
            f"Could not resolve instanceUrl/accessToken for org '{target_org}'."
        )
    return instance_url, access_token


def soql_query(target_org: str, soql: str) -> list[dict]:
    res = run_sf_json(["data", "query", "--target-org", target_org, "--query", soql])
    return (res.get("result") or {}).get("records") or []


def http_get_binary(url: str, access_token: str) -> bytes:
    req = urllib.request.Request(
        url, headers={"Authorization": f"Bearer {access_token}"}
    )
    with urllib.request.urlopen(req) as resp:
        return resp.read()


def download_feedzai_msa_docx(target_org: str) -> Tuple[bytes, str]:
    """Returns the bytes of the FeedzaiMSA .docx and its source file name."""
    rows = soql_query(
        target_org,
        "SELECT Id, Name, GlobalKey FROM DocumentTemplate WHERE Name = '"
        + SOURCE_TEMPLATE_NAME
        + "' AND IsActive = true ORDER BY CreatedDate DESC LIMIT 1",
    )
    if not rows:
        raise SystemExit(
            f"No active DocumentTemplate named '{SOURCE_TEMPLATE_NAME}' found."
        )
    template_id = rows[0]["Id"]
    sys.stderr.write(
        f"[info] FeedzaiMSA DocumentTemplate.Id = {template_id}\n"
    )

    link_rows = soql_query(
        target_org,
        "SELECT Id, ContentDocumentId FROM DocumentTemplateContentDoc "
        + f"WHERE DocumentTemplateId = '{template_id}' LIMIT 1",
    )
    if not link_rows:
        raise SystemExit(
            f"DocumentTemplate {template_id} has no DocumentTemplateContentDoc."
        )
    content_doc_id = link_rows[0]["ContentDocumentId"]

    cv_rows = soql_query(
        target_org,
        "SELECT Id, PathOnClient, FileExtension FROM ContentVersion "
        + f"WHERE ContentDocumentId = '{content_doc_id}' AND IsLatest = true LIMIT 1",
    )
    if not cv_rows:
        raise SystemExit(
            f"No latest ContentVersion for ContentDocument {content_doc_id}."
        )
    content_version_id = cv_rows[0]["Id"]
    source_name = cv_rows[0].get("PathOnClient") or "FeedzaiMSA.docx"
    sys.stderr.write(
        f"[info] FeedzaiMSA ContentVersion.Id = {content_version_id} ({source_name})\n"
    )

    instance_url, access_token = get_org_auth(target_org)
    url = f"{instance_url}/services/data/v66.0/sobjects/ContentVersion/{content_version_id}/VersionData"
    data = http_get_binary(url, access_token)
    sys.stderr.write(f"[info] Downloaded {len(data)} bytes from {url}\n")
    return data, source_name


def download_static_resource_body(target_org: str, name: str) -> bytes:
    rows = soql_query(
        target_org,
        f"SELECT Id, ContentType FROM StaticResource WHERE Name = '{name}' LIMIT 1",
    )
    if not rows:
        raise SystemExit(f"StaticResource '{name}' not found in org.")
    resource_id = rows[0]["Id"]
    instance_url, access_token = get_org_auth(target_org)
    url = f"{instance_url}/services/data/v66.0/sobjects/StaticResource/{resource_id}/Body"
    data = http_get_binary(url, access_token)
    sys.stderr.write(
        f"[info] Downloaded {len(data)} bytes of StaticResource '{name}'\n"
    )
    return data


# -- text replacement helpers ------------------------------------------------

_REPLACEMENTS = [
    # (regex pattern, replacement preserving casing of leading char)
    (re.compile(r"FEEDZAI", flags=re.UNICODE), "QUANTUMBIT"),
    (re.compile(r"Feedzai", flags=re.UNICODE), "QuantumBit"),
    (re.compile(r"feedzai", flags=re.UNICODE), "quantumbit"),
]


def _replace_colors(text: str) -> str:
    """Replace hex color values inside Word attributes (w:val/w:fill/w:color etc).

    Matches both upper and lower case variants and rewrites in upper case to
    keep consistency with the rest of the document.
    """
    for src, dst in COLOR_REPLACEMENTS.items():
        # case-insensitive replace of the bare hex inside double-quoted attrs
        text = re.sub(
            r'(="\s*)' + src + r'(\s*")',
            lambda m, _dst=dst: m.group(1) + _dst + m.group(2),
            text,
            flags=re.IGNORECASE,
        )
    return text


def replace_brand_in_xml(xml_bytes: bytes) -> bytes:
    text = xml_bytes.decode("utf-8")
    for pattern, repl in _REPLACEMENTS:
        text = pattern.sub(repl, text)
    text = _replace_colors(text)
    return text.encode("utf-8")


def find_largest_media_image(zip_in: zipfile.ZipFile) -> Optional[str]:
    candidates: list[Tuple[int, str]] = []
    for info in zip_in.infolist():
        name = info.filename
        if not name.startswith("word/media/"):
            continue
        lower = name.lower()
        if not (
            lower.endswith(".png")
            or lower.endswith(".jpg")
            or lower.endswith(".jpeg")
        ):
            continue
        candidates.append((info.file_size, name))
    if not candidates:
        return None
    candidates.sort(reverse=True)
    largest = candidates[0][1]
    sys.stderr.write(
        f"[info] word/media images detected: {[c[1] for c in candidates]}\n"
        f"[info] Replacing largest as logo: {largest}\n"
    )
    return largest


def build_quantumbit_docx(
    feedzai_bytes: bytes, qb_logo_bytes: bytes
) -> bytes:
    src_buf = io.BytesIO(feedzai_bytes)
    out_buf = io.BytesIO()

    with zipfile.ZipFile(src_buf, "r") as zin:
        target_logo_name = find_largest_media_image(zin)
        with zipfile.ZipFile(out_buf, "w", zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                data = zin.read(item.filename)
                if XML_FILES_TO_REWRITE_GLOB.match(item.filename):
                    new_data = replace_brand_in_xml(data)
                    if new_data != data:
                        sys.stderr.write(
                            f"[info] Rewrote brand mentions in {item.filename}\n"
                        )
                    data = new_data
                elif (
                    target_logo_name is not None
                    and item.filename == target_logo_name
                ):
                    data = qb_logo_bytes
                # Use the same compression and metadata as the source where possible.
                new_info = zipfile.ZipInfo(filename=item.filename, date_time=item.date_time)
                new_info.compress_type = item.compress_type
                new_info.external_attr = item.external_attr
                zout.writestr(new_info, data)
    return out_buf.getvalue()


# -- upload as ContentVersion -----------------------------------------------


def existing_content_document_id(target_org: str, title: str) -> Optional[str]:
    rows = soql_query(
        target_org,
        f"SELECT Id FROM ContentDocument WHERE Title = '{title}' ORDER BY CreatedDate DESC LIMIT 1",
    )
    return rows[0]["Id"] if rows else None


def upload_content_version(
    target_org: str,
    docx_bytes: bytes,
    title: str,
    existing_content_document_id: Optional[str] = None,
) -> str:
    """Upload as new ContentVersion. Returns ContentDocumentId.

    Si se pasa ``existing_content_document_id`` la nueva CV se asocia como
    una nueva versión del mismo ContentDocument (en vez de crear uno nuevo).
    Esto mantiene intacto el link DocumentTemplateContentDoc original.
    """
    instance_url, access_token = get_org_auth(target_org)
    url = f"{instance_url}/services/data/v66.0/sobjects/ContentVersion"
    boundary = "----QuantumBitMSAUploadBoundary"

    entity: dict = {
        "Title": title,
        "PathOnClient": f"{title}.docx",
    }
    if existing_content_document_id:
        entity["ContentDocumentId"] = existing_content_document_id
        entity["ReasonForChange"] = "QuantumBit blue rebrand + clause refresh"
    entity_json = json.dumps(entity)

    parts = []
    parts.append(f"--{boundary}\r\n")
    parts.append(
        "Content-Disposition: form-data; name=\"entity_content\";\r\n"
    )
    parts.append("Content-Type: application/json\r\n\r\n")
    parts.append(entity_json + "\r\n")
    parts.append(f"--{boundary}\r\n")
    parts.append(
        "Content-Disposition: form-data; name=\"VersionData\"; filename=\""
        + f"{title}.docx\"\r\n"
    )
    parts.append(
        "Content-Type: application/vnd.openxmlformats-officedocument.wordprocessingml.document\r\n\r\n"
    )

    head = "".join(parts).encode("utf-8")
    tail = f"\r\n--{boundary}--\r\n".encode("utf-8")
    body = head + docx_bytes + tail

    req = urllib.request.Request(
        url,
        data=body,
        method="POST",
        headers={
            "Authorization": f"Bearer {access_token}",
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
    )
    with urllib.request.urlopen(req) as resp:
        payload = json.loads(resp.read().decode("utf-8"))
    if not payload.get("success") or not payload.get("id"):
        raise SystemExit(f"ContentVersion insert failed: {payload}")
    content_version_id = payload["id"]
    sys.stderr.write(f"[info] Uploaded ContentVersion.Id = {content_version_id}\n")

    rows = soql_query(
        target_org,
        f"SELECT ContentDocumentId FROM ContentVersion WHERE Id = '{content_version_id}' LIMIT 1",
    )
    if not rows:
        raise SystemExit(
            f"Could not resolve ContentDocumentId for ContentVersion {content_version_id}."
        )
    return rows[0]["ContentDocumentId"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--target-org",
        default="vscodeOrg",
        help="sf CLI alias or username of the target org (default: vscodeOrg).",
    )
    parser.add_argument(
        "--output",
        default=None,
        help="Optional path to save the generated .docx locally (debugging).",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Upload a new ContentVersion even if a ContentDocument named "
        f"'{TARGET_DOC_TITLE}' already exists.",
    )
    args = parser.parse_args()

    existing_id = existing_content_document_id(args.target_org, TARGET_DOC_TITLE)
    if existing_id and not args.force:
        sys.stderr.write(
            f"[skip] ContentDocument '{TARGET_DOC_TITLE}' already exists ({existing_id}). "
            "Pass --force to upload a new version.\n"
        )
        print(existing_id)
        return 0

    feedzai_bytes, _ = download_feedzai_msa_docx(args.target_org)
    qb_logo_bytes = download_static_resource_body(
        args.target_org, LOGO_STATIC_RESOURCE_NAME
    )
    docx_bytes = build_quantumbit_docx(feedzai_bytes, qb_logo_bytes)

    if args.output:
        out_path = Path(args.output)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(docx_bytes)
        sys.stderr.write(f"[info] Wrote local copy to {out_path}\n")

    # Si ya existe el ContentDocument, subimos como nueva VERSION de ese
    # mismo documento (preserva el DocumentTemplateContentDoc link). Si no
    # existe, creamos uno nuevo.
    content_document_id = upload_content_version(
        args.target_org,
        docx_bytes,
        TARGET_DOC_TITLE,
        existing_content_document_id=existing_id if args.force else None,
    )
    sys.stderr.write(
        f"[done] QuantumBitMSA ContentDocument.Id = {content_document_id}\n"
    )
    print(content_document_id)
    return 0


if __name__ == "__main__":
    sys.exit(main())
