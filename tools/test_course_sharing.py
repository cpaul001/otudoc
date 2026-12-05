"""Run the live sharing scenario against the OTUDOC project with three temporary users."""
import re
import json
import secrets
import uuid
from pathlib import Path

import requests


ROOT = Path(__file__).resolve().parents[1]
FIREBASE = json.loads((ROOT / "android/app/google-services.json").read_text())
FIREBASE_KEY = FIREBASE["client"][0]["api_key"][0]["current_key"]
CONFIG = (ROOT / "lib/app/supabase_setup.dart").read_text()
PROJECT = re.search(r"https://[a-z]+\.supabase\.co", CONFIG).group()
PUBLIC_KEY = re.search(r"sb_publishable_[\w-]+", CONFIG).group()
COURSE = "CSCI 3101U"


def call(method, route, token=None, **kwargs):
    headers = {"apikey": PUBLIC_KEY}
    if token:
        headers["Authorization"] = "Bearer " + token
    headers.update(kwargs.pop("headers", {}))
    return requests.request(method, PROJECT + route, headers=headers, timeout=20, **kwargs)


def check(response, accepted=(200, 201, 204)):
    if response.status_code not in accepted:
        raise RuntimeError(f"{response.request.method} {response.request.path_url.split('?')[0]} returned {response.status_code}: {response.text[:220]}")
    return response


def firebase(action, body):
    response = requests.post(
        f"https://identitytoolkit.googleapis.com/v1/accounts:{action}",
        params={"key": FIREBASE_KEY}, json=body, timeout=20)
    if not response.ok:
        raise RuntimeError(f"Firebase {action} failed ({response.status_code})")
    return response.json()


def test_sharing():
    check(call("GET", "/rest/v1/otu_resources?limit=0"))
    tokens = []
    document_id = None
    payload = sample_pdf()
    key = f"shared/{uuid.uuid4().hex}.pdf"
    files = "/storage/v1/object/course-pdfs/" + key
    read = "/storage/v1/object/authenticated/course-pdfs/" + key
    members = "/rest/v1/otu_members"
    resources = "/rest/v1/otu_resources"
    saved = "/rest/v1/otu_saved"

    def action(token, operation):
        return call("POST", "/rest/v1/rpc/otu_action", token, json={"resource_id": document_id, "action": operation})

    def preview(token):
        return call("POST", "/functions/v1/course-pdf", token, json={"id":document_id})

    def visible(token):
        return check(call("GET", resources, token, params={
            "id": f"eq.{document_id}", "course": f"eq.{COURSE}", "ready": "eq.true",
        })).json()

    try:
        for _ in range(3):
            account = firebase("signUp", {"email": f"otudoc-test-{uuid.uuid4().hex}@ontariotechu.net",
                "password": secrets.token_urlsafe(30), "returnSecureToken": True})
            tokens.append(account["idToken"])
        author, member, outsider = tokens
        for token in (author, member):
            check(call("POST", members, token, json={"course": COURSE}))
        details = {"title":"Sharing test", "type":"notes", "semester":"Fall 2026",
                   "date":"2026-12-02", "name":"sample.pdf", "size":len(payload)}
        row = check(call("POST", resources, author, headers={"Prefer":"return=representation"},
                     json={"course":COURSE, "details":details, "object_key":key})).json()[0]
        document_id = row["id"]
        check(call("POST", files, author, data=payload, headers={"Content-Type":"application/pdf", "cache-control":"max-age=0"}))
        assert not visible(author) and not visible(member)
        check(action(author, "publish"))
        assert visible(author) == visible(member) and visible(member)
        assert not visible(outsider) and not visible(None)
        check(call("GET", read, member), (400,401,403,404))
        downloaded = check(preview(member)).content
        assert check(preview(author)).content == downloaded == payload
        print("Uploader and classmate listed the same PDF and opened identical bytes.")
        check(preview(outsider), (400,401,403,404))
        check(preview(None), (400,401,403,404))
        assert not action(member,"delete").ok
        check(call("POST", saved, member, json={"resource":document_id}))
        bookmark = {"resource":f"eq.{document_id}"}
        check(call("DELETE", members, member, params={"course":f"eq.{COURSE}"}))
        assert not visible(member)
        check(preview(member), (400,401,403,404))
        check(call("POST", members, member, json={"course":COURSE}))
        check(action(author,"delete"))
        assert not visible(member) and not check(call("GET", saved, member, params=bookmark)).json()
        check(preview(member), (400,401,403,404))
        check(action(author,"undo"))
        assert visible(member) and check(call("GET", saved, member, params=bookmark)).json()
        assert check(preview(member)).content == payload
        check(action(author,"delete"))
        print("Passed fresh-account sharing, membership isolation, bookmark visibility, author deletion and Undo.")
        assert downloaded == payload
        print(f"Verify cron cleanup for resource {document_id} and object {key}.")
    finally:
        try:
            if document_id is not None and tokens and check(call(
                "GET", resources, tokens[0], params={"id": f"eq.{document_id}"},
            )).json():
                check(action(tokens[0], "delete"))
        finally:
            for token in tokens:
                try:
                    check(call("DELETE", members, token, params={"course":f"eq.{COURSE}"}))
                finally:
                    firebase("delete", {"idToken": token})


def sample_pdf():
    # Generate a one-page test document with a valid cross-reference table.
    stream = b"BT /F1 16 Tf 50 720 Td (SAMPLE) Tj ET"
    objects = [b"<< /Type /Catalog /Pages 2 0 R >>",
               b"<< /Type /Pages /Count 1 /Kids [3 0 R] >>",
               b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
               b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
               b"<< /Length %d >>\nstream\n" % len(stream) + stream + b"\nendstream"]
    pdf = bytearray(b"%PDF-1.4\n")
    offsets = []
    for n, obj in enumerate(objects, 1):
        offsets.append(len(pdf))
        pdf.extend(f"{n} 0 obj\n".encode() + obj + b"\nendobj\n")
    xref = len(pdf)
    pdf.extend(b"xref\n0 6\n0000000000 65535 f \n")
    for offset in offsets:
        pdf.extend(f"{offset:010} 00000 n \n".encode())
    pdf.extend(f"trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return bytes(pdf)


if __name__ == "__main__":
    test_sharing()
