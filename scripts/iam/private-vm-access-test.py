#!/usr/bin/env python3
import argparse
import json
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

IMDS_TOKEN_URL = "http://169.254.169.254/metadata/identity/oauth2/token"


def get_token(resource, client_id):
    query = urllib.parse.urlencode({
        "api-version": "2018-02-01",
        "resource": resource,
        "client_id": client_id,
    })
    request = urllib.request.Request(
        f"{IMDS_TOKEN_URL}?{query}",
        headers={"Metadata": "true"},
    )
    with urllib.request.urlopen(request, timeout=5) as response:
        return json.load(response)["access_token"]


def call(method, url, token, data=None, headers=None):
    request_headers = {"Authorization": f"Bearer {token}"}
    if headers:
        request_headers.update(headers)
    request = urllib.request.Request(
        url,
        data=data,
        method=method,
        headers=request_headers,
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()
    except urllib.error.URLError as error:
        return 0, str(error).encode()


def expect(name, method, url, token, expected, data=None, headers=None):
    status, body = call(method, url, token, data=data, headers=headers)
    ok = status in expected
    print(f"{'PASS' if ok else 'FAIL'}: {name} (HTTP {status})")
    if not ok:
        print(body.decode(errors="replace")[:500])
    return ok


def main():
    parser = argparse.ArgumentParser(
        description="Test Storage and Key Vault access from the private VM."
    )
    parser.add_argument("--client-id", required=True)
    parser.add_argument("--storage-account", required=True)
    parser.add_argument("--container", required=True)
    parser.add_argument("--key-vault", required=True)
    args = parser.parse_args()

    try:
        storage_token = get_token("https://storage.azure.com/", args.client_id)
        vault_token = get_token("https://vault.azure.net", args.client_id)
    except Exception as error:
        print(f"FAIL: could not obtain a managed identity token: {error}", file=sys.stderr)
        return 1

    blob_name = f"iam-access-test-{uuid.uuid4().hex}.txt"
    storage_url = (
        f"https://{args.storage_account}.blob.core.windows.net/"
        f"{args.container}"
    )
    blob_url = f"{storage_url}/{blob_name}"
    vault_url = f"https://{args.key_vault}.vault.azure.net"

    results = []
    results.append(expect(
        "list blobs in the container",
        "GET",
        f"{storage_url}?restype=container&comp=list",
        storage_token,
        {200},
        headers={"x-ms-version": "2023-11-03"},
    ))

    payload = b"iam access test\n"
    results.append(expect(
        "upload a test blob",
        "PUT",
        blob_url,
        storage_token,
        {201},
        data=payload,
        headers={
            "x-ms-version": "2023-11-03",
            "x-ms-blob-type": "BlockBlob",
            "Content-Type": "text/plain",
            "Content-Length": str(len(payload)),
        },
    ))

    results.append(expect(
        "delete the test blob",
        "DELETE",
        blob_url,
        storage_token,
        {202, 204},
        headers={"x-ms-version": "2023-11-03"},
    ))

    results.append(expect(
        "read the application secret",
        "GET",
        f"{vault_url}/secrets/app-db-connection-string?api-version=7.4",
        vault_token,
        {200},
    ))

    results.append(expect(
        "delete a Key Vault secret (must be denied)",
        "DELETE",
        f"{vault_url}/secrets/iam-test-{uuid.uuid4().hex}?api-version=7.4",
        vault_token,
        {403},
    ))

    if all(results):
        print("All private VM access checks passed.")
        return 0

    print("Some access checks failed.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
