
import { createClient } from "npm:@supabase/supabase-js@2.49.4";

// =====================================================
// UPP ONE
// MODULE 3.3A-3B
// SECURE DOCUMENT UPLOAD EDGE FUNCTION
// =====================================================

const MAX_FILE_SIZE = 10 * 1024 * 1024;

const BUCKET = "upp-documents";

const ALLOWED_ORIGIN =
  "https://sebutpro-my.github.io";

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const CORS_HEADERS = {

  "Access-Control-Allow-Origin":
    ALLOWED_ORIGIN,

  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info, x-document-meta",

  "Access-Control-Allow-Methods":
    "POST, OPTIONS",

  "Access-Control-Max-Age":
    "600",

  "Cache-Control":
    "no-store",

  "Vary":
    "Origin",

  "X-Content-Type-Options":
    "nosniff",

};

// =====================================================
// 01. RESPONSE HELPER
// =====================================================

function respond(
  status: number,
  body: Record<string, unknown>,
): Response {

  return new Response(
    JSON.stringify(body),
    {
      status,
      headers: {
        ...CORS_HEADERS,
        "Content-Type":
          "application/json; charset=utf-8",
      },
    },
  );

}

// =====================================================
// 02. REQUEST ERROR
// =====================================================

class RequestError extends Error {

  status: number;
  code: string;

  constructor(
    status: number,
    code: string,
  ) {

    super(code);

    this.status = status;
    this.code = code;

  }

}

// =====================================================
// 03. DOCUMENT METADATA
// =====================================================

interface DocumentMetadata {

  correspondence_id: string;

  request_id: string;

  document_kind: string;

  title: string;

  original_file_name: string;

}

function readMetadata(
  request: Request,
): DocumentMetadata {

  const header =
    request.headers.get(
      "x-document-meta",
    );

  if (!header || header.length > 8000) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_METADATA",
    );

  }

  let data: Record<string, unknown>;

  try {

    data = JSON.parse(
      decodeURIComponent(header),
    );

  } catch {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_METADATA",
    );

  }

  if (
    !data ||
    typeof data !== "object" ||
    Array.isArray(data)
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_METADATA",
    );

  }

  const correspondenceId =
    data.correspondence_id;

  const requestId =
    data.request_id;

  const documentKind =
    data.document_kind;

  const rawTitle =
    data.title;

  const fileName =
    data.original_file_name;

  if (
    typeof correspondenceId !== "string" ||
    !UUID_PATTERN.test(correspondenceId) ||
    typeof requestId !== "string" ||
    !UUID_PATTERN.test(requestId)
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_IDENTITY",
    );

  }

  if (
    documentKind !== "original" &&
    documentKind !== "attachment"
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_KIND",
    );

  }

  if (
    typeof rawTitle !== "string" ||
    rawTitle.trim().length < 1 ||
    rawTitle.trim().length > 500 ||
    /[\u0000-\u001f\u007f]/.test(rawTitle)
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_TITLE",
    );

  }

  if (
    typeof fileName !== "string" ||
    fileName.length < 1 ||
    fileName.length > 255 ||
    /[\u0000-\u001f\u007f/\\]/.test(fileName) ||
    !fileName.toLowerCase().endsWith(".pdf")
  ) {

    throw new RequestError(
      400,
      "INVALID_PDF_FILENAME",
    );

  }

  return {

    correspondence_id:
      correspondenceId.toLowerCase(),

    request_id:
      requestId.toLowerCase(),

    document_kind:
      documentKind,

    title:
      rawTitle.trim(),

    original_file_name:
      fileName,

  };

}

// =====================================================
// 04. VERIFIED JWT CLAIM EXTRACTION
// =====================================================

// This helper does NOT independently verify a JWT.
// Call it only after Supabase Auth has verified
// the original access token using getUser().

function readVerifiedClaims(
  token: string,
  verifiedUserId: string,
): Record<string, unknown> {

  try {

    const parts = token.split(".");

    if (parts.length !== 3) {

      throw new Error("Invalid JWT");

    }

    let payload = parts[1]
      .replace(/-/g, "+")
      .replace(/_/g, "/");

    payload += "=".repeat(
      (4 - payload.length % 4) % 4,
    );

    const decoded =
      Uint8Array.from(
        atob(payload),
        (character) =>
          character.charCodeAt(0),
      );

    const claims = JSON.parse(
      new TextDecoder().decode(decoded),
    );

    if (
      claims.role !== "authenticated" ||
      claims.sub !== verifiedUserId ||
      typeof claims.session_id !== "string" ||
      !UUID_PATTERN.test(claims.session_id) ||
      typeof claims.exp !== "number" ||
      !Number.isSafeInteger(claims.exp) ||
      claims.exp <= Date.now() / 1000 ||
      !Array.isArray(claims.amr) ||
      claims.amr.length === 0 ||
      !claims.amr.every(
        (entry: unknown) =>
          entry !== null &&
          typeof entry === "object" &&
          (entry as Record<string, unknown>)
            .method === "password",
      )
    ) {

      throw new Error(
        "Unauthorized session",
      );

    }

    return {

      role: "authenticated",

      sub: claims.sub,

      session_id: claims.session_id,

      amr: claims.amr,

      exp: claims.exp,

    };

  } catch {

    throw new RequestError(
      401,
      "INVALID_AUTH_SESSION",
    );

  }

}

// =====================================================
// 05. BOUNDED FILE READING
// =====================================================

async function readFile(
  request: Request,
): Promise<Uint8Array> {

  const contentType =
    request.headers.get(
      "content-type",
    )?.split(";")[0]
      .trim()
      .toLowerCase();

  if (
    contentType !== "application/pdf"
  ) {

    throw new RequestError(
      415,
      "PDF_REQUIRED",
    );

  }

  const declaredLength =
    request.headers.get(
      "content-length",
    );

  if (declaredLength !== null) {

    const size =
      Number(declaredLength);

    if (
      !Number.isSafeInteger(size) ||
      size < 1
    ) {

      throw new RequestError(
        400,
        "INVALID_FILE_SIZE",
      );

    }

    if (size > MAX_FILE_SIZE) {

      throw new RequestError(
        413,
        "FILE_TOO_LARGE",
      );

    }

  }

  if (!request.body) {

    throw new RequestError(
      400,
      "EMPTY_FILE",
    );

  }

  const reader =
    request.body.getReader();

  const chunks: Uint8Array[] = [];

  let total = 0;

  try {

    while (true) {

      const { done, value } =
        await reader.read();

      if (done) break;

      total += value.byteLength;

      if (total > MAX_FILE_SIZE) {

        await reader.cancel();

        throw new RequestError(
          413,
          "FILE_TOO_LARGE",
        );

      }

      chunks.push(value);

    }

  } finally {

    reader.releaseLock();

  }

  if (total === 0) {

    throw new RequestError(
      400,
      "EMPTY_FILE",
    );

  }

  const bytes =
    new Uint8Array(total);

  let offset = 0;

  for (const chunk of chunks) {

    bytes.set(chunk, offset);

    offset += chunk.byteLength;

  }

  return bytes;

}

// =====================================================
// 06. BASIC PDF CONTENT VALIDATION
// =====================================================

// This checks basic PDF structure.
// It is not a complete PDF parser or malware scanner.

function validatePdf(
  bytes: Uint8Array,
): void {

  if (bytes.length < 64) {

    throw new RequestError(
      422,
      "INVALID_PDF_CONTENT",
    );

  }

  const decoder =
    new TextDecoder();

  const header = decoder.decode(
    bytes.subarray(0, 16),
  );

  if (
    !/^%PDF-(1\.[0-7]|2\.0)(?:\r\n|\r|\n)/
      .test(header)
  ) {

    throw new RequestError(
      422,
      "INVALID_PDF_HEADER",
    );

  }

  const tail = decoder.decode(
    bytes.subarray(
      Math.max(0, bytes.length - 4096),
    ),
  );

  const trailer = tail.match(
    /startxref[\t\r\n ]+([0-9]+)[\t\r\n ]+%%EOF[\t\r\n\f ]*$/,
  );

  if (!trailer) {

    throw new RequestError(
      422,
      "INVALID_PDF_TRAILER",
    );

  }

  const xrefOffset =
    Number(trailer[1]);

  if (
    !Number.isSafeInteger(xrefOffset) ||
    xrefOffset < 1 ||
    xrefOffset >= bytes.length
  ) {

    throw new RequestError(
      422,
      "INVALID_PDF_STRUCTURE",
    );

  }

  const xrefHeader =
    decoder.decode(
      bytes.subarray(
        xrefOffset,
        Math.min(
          xrefOffset + 64,
          bytes.length,
        ),
      ),
    );

  if (
    !/^xref(?:\s|$)/.test(xrefHeader) &&
    !/^\d+\s+\d+\s+obj(?:\s|$)/
      .test(xrefHeader)
  ) {

    throw new RequestError(
      422,
      "INVALID_PDF_XREF",
    );

  }

}

// =====================================================
// 07. SHA-256 CHECKSUM
// =====================================================

async function sha256(
  bytes: Uint8Array,
): Promise<string> {

  const buffer =
    new Uint8Array(bytes).buffer;

  const digest =
    await crypto.subtle.digest(
      "SHA-256",
      buffer,
    );

  return Array.from(
    new Uint8Array(digest),
  ).map(
    (byte) =>
      byte.toString(16).padStart(2, "0"),
  ).join("");

}

// =====================================================
// 08. STABLE DOCUMENT IDENTIFIER
// =====================================================

// A retry with the same actor, parent record and
// request ID generates the same document ID.
// Different request IDs represent new uploads.

async function createDocumentId(
  actorId: string,
  metadata: DocumentMetadata,
): Promise<string> {

  const input =
    new TextEncoder().encode(
      [
        "upp-one-document-v1",
        actorId,
        metadata.correspondence_id,
        metadata.request_id,
      ].join(":"),
    );

  const digest =
    await crypto.subtle.digest(
      "SHA-256",
      input,
    );

  const bytes =
    new Uint8Array(digest).slice(0, 16);

  bytes[6] =
    (bytes[6] & 0x0f) | 0x80;

  bytes[8] =
    (bytes[8] & 0x3f) | 0x80;

  const hex = Array.from(bytes)
    .map(
      (byte) =>
        byte.toString(16).padStart(2, "0"),
    )
    .join("");

  return [

    hex.slice(0, 8),

    hex.slice(8, 12),

    hex.slice(12, 16),

    hex.slice(16, 20),

    hex.slice(20, 32),

  ].join("-");

}

// =====================================================
// 09. MAIN EDGE FUNCTION
// =====================================================

Deno.serve(async (request: Request) => {

  const origin =
    request.headers.get("origin");

  if (
    origin !== null &&
    origin !== ALLOWED_ORIGIN
  ) {

    return respond(403, {

      success: false,

      code: "ORIGIN_NOT_ALLOWED",

    });

  }

  if (request.method === "OPTIONS") {

    return new Response(null, {

      status: 204,

      headers: CORS_HEADERS,

    });

  }

  if (request.method !== "POST") {

    return respond(405, {

      success: false,

      code: "METHOD_NOT_ALLOWED",

    });

  }

  // ================================================
  // RELEASE GATE
  // Default: upload disabled.
  // ================================================

  if (
    Deno.env.get(
      "UPP_DOCUMENT_UPLOAD_ENABLED",
    ) !== "true"
  ) {

    return respond(503, {

      success: false,

      code: "DOCUMENT_UPLOAD_DISABLED",

    });

  }

  try {

    // ==============================================
    // A. REQUIRED SERVER CONFIGURATION
    // ==============================================

    const supabaseUrl =
      Deno.env.get("SUPABASE_URL");

    const anonKey =
      Deno.env.get("SUPABASE_ANON_KEY");

    const serviceKey =
      Deno.env.get(
        "SUPABASE_SERVICE_ROLE_KEY",
      );

    if (
      !supabaseUrl ||
      !anonKey ||
      !serviceKey
    ) {

      throw new RequestError(
        503,
        "SERVICE_CONFIGURATION_ERROR",
      );

    }

    // ==============================================
    // B. AUTHENTICATE CALLER
    // ==============================================

    const authorization =
      request.headers.get(
        "authorization",
      );

    const match =
      authorization?.match(
        /^Bearer\s+(\S+)$/i,
      );

    if (!match) {

      throw new RequestError(
        401,
        "AUTHENTICATION_REQUIRED",
      );

    }

    const token = match[1];

    const userClient = createClient(
      supabaseUrl,
      anonKey,
      {
        global: {
          headers: {
            Authorization:
              `Bearer ${token}`,
          },
        },
        auth: {
          persistSession: false,
          autoRefreshToken: false,
          detectSessionInUrl: false,
        },
      },
    );

    const {
      data: userData,
      error: userError,
    } = await userClient.auth.getUser(
      token,
    );

    if (
      userError ||
      !userData.user
    ) {

      throw new RequestError(
        401,
        "INVALID_AUTHENTICATION",
      );

    }

    const actorId =
      userData.user.id;

    const actorClaims =
      readVerifiedClaims(
        token,
        actorId,
      );

    // ==============================================
    // C. VALIDATE REQUEST METADATA
    // ==============================================

    const metadata =
      readMetadata(request);

    // ==============================================
    // D. AUTHORIZE PARENT CORRESPONDENCE
    // ==============================================

    const {
      data: allowed,
      error: authorizationError,
    } = await userClient.rpc(

      "authorize_correspondence_document_upload",

      {

        p_correspondence_id:
          metadata.correspondence_id,

      },

    );

    if (authorizationError) {

      if (
        authorizationError.code === "42501" ||
        authorizationError.code === "P0002"
      ) {

        throw new RequestError(
          403,
          "DOCUMENT_UPLOAD_ACCESS_DENIED",
        );

      }

      throw new RequestError(
        503,
        "AUTHORIZATION_UNAVAILABLE",
      );

    }

    if (allowed !== true) {

      throw new RequestError(
        403,
        "DOCUMENT_UPLOAD_ACCESS_DENIED",
      );

    }

    // ==============================================
    // E. VALIDATE PDF AND CALCULATE CHECKSUM
    // ==============================================

    const fileBytes =
      await readFile(request);

    validatePdf(fileBytes);

    const checksum =
      await sha256(fileBytes);

    const documentId =
      await createDocumentId(
        actorId,
        metadata,
      );

    const storagePath =

      `correspondence/` +

      `${metadata.correspondence_id}/` +

      `${documentId}.pdf`;

    // ==============================================
    // F. CREATE TRUSTED BACKEND CLIENT
    // ==============================================

    // Do not forward the user's Authorization header
    // to this privileged server-side client.

    const backendClient = createClient(
      supabaseUrl,
      serviceKey,
      {
        auth: {
          persistSession: false,
          autoRefreshToken: false,
          detectSessionInUrl: false,
        },
      },
    );

    // ==============================================
    // G. UPLOAD TO PRIVATE STORAGE
    // ==============================================

    const {
      error: uploadError,
    } = await backendClient.storage

      .from(BUCKET)

      .upload(
        storagePath,
        fileBytes,
        {

          contentType:
            "application/pdf",

          cacheControl:
            "0",

          upsert:
            false,

        },
      );

    // An existing object may be a previous retry.
    // Verify actual content before reusing it.

    if (uploadError) {

      const {

        data: existingFile,

        error: existingError,

      } = await backendClient.storage

        .from(BUCKET)

        .download(storagePath);

      if (
        existingError ||
        !existingFile
      ) {

        throw new RequestError(
          503,
          "STORAGE_UPLOAD_UNCONFIRMED",
        );

      }

      if (
        existingFile.size !==
          fileBytes.byteLength
      ) {

        throw new RequestError(
          409,
          "DOCUMENT_CONTENT_CONFLICT",
        );

      }

      const existingBytes =
        new Uint8Array(
          await existingFile.arrayBuffer(),
        );

      const existingChecksum =
        await sha256(existingBytes);

      if (
        existingChecksum !== checksum
      ) {

        throw new RequestError(
          409,
          "DOCUMENT_CONTENT_CONFLICT",
        );

      }

    }

    // ==============================================
    // H. REGISTER DOCUMENT METADATA
    // ==============================================

    // Registration RPC revalidates the actor's
    // live session and correspondence authorization.

    const {

      data: registration,

      error: registrationError,

    } = await backendClient.rpc(

      "register_correspondence_document",

      {

        p_actor_claims:
          actorClaims,

        p_correspondence_id:
          metadata.correspondence_id,

        p_document_id:
          documentId,

        p_document_kind:
          metadata.document_kind,

        p_title:
          metadata.title,

        p_original_file_name:
          metadata.original_file_name,

        p_file_size:
          fileBytes.byteLength,

        p_checksum:
          checksum,

      },

    );

    if (registrationError) {

      // Never automatically delete the uploaded file
      // on an uncertain registration result.
      //
      // The transaction might already have committed.
      // Preserve the private object for safe retry
      // and later orphan reconciliation.

      if (
        registrationError.code === "42501" ||
        registrationError.code === "P0002"
      ) {

        return respond(403, {

          success: false,

          code:
            "REGISTRATION_ACCESS_DENIED",

          request_id:
            metadata.request_id,

        });

      }

      if (
        registrationError.code === "23505"
      ) {

        return respond(409, {

          success: false,

          code:
            "DOCUMENT_REGISTRATION_CONFLICT",

          request_id:
            metadata.request_id,

        });

      }

      return respond(503, {

        success: false,

        code:
          "REGISTRATION_UNCONFIRMED",

        retryable:
          true,

        request_id:
          metadata.request_id,

      });

    }

    if (

      !registration ||

      registration.success !== true ||

      registration.document_id !== documentId ||

      ![
        "registered",
        "already_registered",
      ].includes(registration.status)

    ) {

      return respond(503, {

        success: false,

        code:
          "REGISTRATION_UNCONFIRMED",

        retryable:
          true,

        request_id:
          metadata.request_id,

      });

    }

    // ==============================================
    // I. SUCCESS RESPONSE
    // ==============================================

    return respond(200, {

      success:
        true,

      status:
        registration.status,

      document_id:
        documentId,

      correspondence_id:
        metadata.correspondence_id,

      request_id:
        metadata.request_id,

      title:
        metadata.title,

      original_file_name:
        metadata.original_file_name,

      mime_type:
        "application/pdf",

      file_size:
        fileBytes.byteLength,

    });

  } catch (error) {

    if (error instanceof RequestError) {

      return respond(error.status, {

        success:
          false,

        code:
          error.code,

        retryable:
          error.status === 503,

      });

    }

    // Avoid exposing credentials, JWTs, file content,
    // private storage references or SQL errors.

    console.error(
      "UPP ONE document upload request failed",
    );

    return respond(503, {

      success:
        false,

      code:
        "DOCUMENT_UPLOAD_UNCONFIRMED",

      retryable:
        true,

    });

  }

});
