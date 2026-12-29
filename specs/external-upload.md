# External Document Upload Spec

## Overview

Claimants and hospitals upload requested documents via a secure, no-login web page. They receive a link by SMS or email. No authentication is required — the link itself contains a signed token that grants access.

## Screen (from UI/UX mockups)

### "Send the documents we asked for"
- **Header:** "Send the documents we asked for"
- **Subtext:** "We need a few more papers to finish your claim. You can send them here. It takes a few minutes."
- **Case reference:** Pink card showing "Your claim — CASE-XXXX"
- **Right sidebar — Upload form:**
  - "Who is sending these?" — Radio: Claimant / Hospital
  - "Document 1" — File browser
  - "Document 2" — File browser (additional slots appear as needed)
  - Helper text: "Photos and PDFs both work."
  - "Send documents" button
- **Badge:** "For claimants and hospitals" (top right, indicating this is an external page)

## Flow

1. Investigator clicks "Yes, request documents" on the workbench
2. System generates a signed token (JWT) containing: case_id, request_id, expiry (24 hours)
3. System sends SMS/email to claimant/hospital with the upload URL: `https://<domain>/upload/<token>`
4. Claimant/hospital opens the link in their browser
5. Page validates the token (calls `GET /api/v1/external/upload/<token>`)
6. If valid: shows the upload form with case reference
7. If expired/invalid: shows "This link has expired. Contact your insurer."
8. Claimant/hospital uploads files via presigned S3 URLs
9. After upload, documents are linked to the case
10. Investigator is notified that documents were received

## Security

- **No login required** — the signed token IS the authentication
- **Token contents:** `{case_id, request_id, exp, iat}` signed with a secret key
- **Token expiry:** 24 hours (configurable)
- **Single-purpose:** Token scopes access to uploading documents for ONE specific case
- **Rate limiting:** Max 10 uploads per token to prevent abuse
- **File validation:** Same rules as internal upload (PDF, JPEG, PNG, TIFF; max 50 MB per file)
- **No case data exposed:** The page shows only the case display ID, nothing else about the case
- **HTTPS only:** The upload page is served via CloudFront with HSTS

## Technical Implementation

### Token Generation
```python
import jwt
from datetime import datetime, timedelta

def generate_upload_token(case_id: str, request_id: str, secret: str) -> str:
    payload = {
        "case_id": case_id,
        "request_id": request_id,
        "purpose": "document_upload",
        "iat": datetime.utcnow(),
        "exp": datetime.utcnow() + timedelta(hours=24)
    }
    return jwt.encode(payload, secret, algorithm="HS256")
```

### Upload Page Route
- Served by the same React SPA but on a separate route: `/upload/:token`
- This route does NOT require MSAL authentication
- Minimal page — no nav bar, no case queue, just the upload form
- The page calls the external upload API endpoints only

### API Endpoints
- `GET /api/v1/external/upload/<token>` — Validate token, return case display ID
- `POST /api/v1/external/upload/<token>` — Get presigned URLs for file upload
- Both endpoints bypass the normal JWT authorizer (token-based auth instead)

### File Upload Flow
1. Frontend calls `POST /api/v1/external/upload/<token>` with file metadata
2. Backend validates token, generates presigned S3 PUT URLs
3. Frontend uploads files directly to S3 using presigned URLs
4. Frontend calls a confirmation endpoint to notify that upload is complete
5. Backend links the uploaded documents to the case
6. Notification sent to the assigned investigator

## Edge Cases

- **Expired token:** Show friendly message, suggest contacting insurer
- **Already-uploaded documents:** Allow re-upload (new documents, not replacement)
- **Large files:** Multipart upload for files > 10 MB
- **Mobile upload:** Camera capture should work (accept attribute includes image/* on file input)
- **Multiple uploads:** Claimant can return to the link multiple times within 24 hours
